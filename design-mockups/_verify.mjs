// Click-test all 5 prototypes per huashu skill rule.
// Verifies: zero pageerror, key interactions fire, basic DOM landmarks present.

import { chromium } from 'playwright';
import { fileURLToPath, pathToFileURL } from 'url';
import { dirname, join } from 'path';
const __dirname = dirname(fileURLToPath(import.meta.url));

const tests = [
  {
    file: 'dashboard-v1.html',
    steps: async (page) => {
      // 1) section headers visible
      const sections = await page.locator('.section .section-header .title').allTextContents();
      assertIncludesAll(sections, ['Breakfast', 'Lunch', 'Snacks', 'Dinner']);
      // 2) click ⋯ on first meal → popover opens → click Remove → modal opens
      await page.locator('[data-menu="m1"]').click();
      await page.waitForSelector('#menuPopover.open', { timeout: 1500 });
      await page.locator('#menuDelete').click();
      await page.waitForSelector('#deleteModal.open', { timeout: 1500 });
      await page.locator('#confirmDelete').click();
      // meal row gone
      const gone = await page.locator('[data-meal="m1"]').count();
      if (gone !== 0) throw new Error('meal m1 not removed');
    }
  },
  {
    file: 'dashboard-v2.html',
    steps: async (page) => {
      const bands = await page.locator('.time-band .band-name').allTextContents();
      assertIncludesAll(bands, ['Morning', 'Midday', 'Afternoon', 'Evening']);
      await page.locator('[data-menu="t3"]').click();
      await page.waitForSelector('#menuPopover.open');
      await page.locator('#menuDelete').click();
      await page.waitForSelector('#deleteModal.open');
      await page.locator('#cancelDelete').click();
      const stillOpen = await page.locator('#deleteModal.open').count();
      if (stillOpen !== 0) throw new Error('cancel did not close modal');
    }
  },
  {
    file: 'dashboard-v3.html',
    steps: async (page) => {
      const titles = await page.locator('.v3-section-head .title').allTextContents();
      assertIncludesAll(titles, ['Breakfast', 'Lunch', 'Snacks', 'Dinner']);
      const stripCount = await page.locator('.plate-strip').count();
      if (stripCount < 4) throw new Error('expected ≥4 plate strips');
      // plate menu → delete
      await page.locator('[data-menu="p1"]').click();
      await page.waitForSelector('#menuPopover.open');
      await page.locator('#menuDelete').click();
      await page.waitForSelector('#deleteModal.open');
      await page.locator('#confirmDelete').click();
      if ((await page.locator('[data-meal="p1"]').count()) !== 0) throw new Error('plate p1 not removed');
    }
  },
  {
    file: 'refine.html',
    steps: async (page) => {
      // dropdown closed by default
      const closed = await page.locator('#dd:not(.open)').count();
      if (closed !== 1) throw new Error('dropdown should start closed');
      // open dropdown
      await page.locator('#ddTrigger').click();
      await page.waitForSelector('#dd.open');
      // pick Custom…
      await page.locator('.dropdown-list .custom-btn').click();
      await page.waitForSelector('#customWrap.open');
      // type a name and confirm
      await page.locator('#customInput').fill('Post-workout');
      await page.locator('#customUse').click();
      const label = await page.locator('#ddLabel').textContent();
      if (label.trim() !== 'Post-workout') throw new Error(`expected label 'Post-workout', got '${label}'`);
      // Save button still has kcal
      const saveTxt = await page.locator('#saveBtn').textContent();
      if (!/Save to log/i.test(saveTxt) || !/kcal/i.test(saveTxt)) throw new Error('save button text wrong');
    }
  },
  {
    file: 'camera.html',
    steps: async (page) => {
      // gallery sits LEFT of shutter
      const galleryBox = await page.locator('#galleryBtn').boundingBox();
      const shutterBox = await page.locator('#shutter').boundingBox();
      if (!galleryBox || !shutterBox) throw new Error('missing camera elements');
      if (galleryBox.x >= shutterBox.x) throw new Error(`gallery (x=${galleryBox.x}) should be left of shutter (x=${shutterBox.x})`);
      // gallery is 44×44 (allow ±2)
      if (Math.abs(galleryBox.width - 44) > 2 || Math.abs(galleryBox.height - 44) > 2) {
        throw new Error(`gallery size ${galleryBox.width}x${galleryBox.height} not 44×44`);
      }
    }
  }
];

function assertIncludesAll(arr, needles) {
  const joined = arr.join(' | ');
  for (const n of needles) {
    if (!arr.some(x => x.includes(n))) {
      throw new Error(`expected to find "${n}" in [${joined}]`);
    }
  }
}

(async () => {
  const browser = await chromium.launch();
  const ctx = await browser.newContext({ viewport: { width: 800, height: 1100 } });
  const errors = [];
  let pass = 0, fail = 0;

  for (const t of tests) {
    const page = await ctx.newPage();
    page.on('pageerror', e => errors.push(`[${t.file}] pageerror: ${e.message}`));
    page.on('console', m => { if (m.type() === 'error') errors.push(`[${t.file}] console: ${m.text()}`); });

    const url = pathToFileURL(join(__dirname, t.file)).href;
    try {
      await page.goto(url, { waitUntil: 'load' });
      await page.waitForTimeout(300);
      await t.steps(page);
      console.log(`PASS  ${t.file}`);
      pass++;
    } catch (e) {
      console.log(`FAIL  ${t.file}  ${e.message}`);
      fail++;
    }
    await page.close();
  }

  await browser.close();

  if (errors.length) {
    console.log('\n--- console / pageerror ---');
    errors.forEach(e => console.log(e));
  }
  console.log(`\nResult: ${pass} pass · ${fail} fail · ${errors.length} runtime errors`);
  process.exit(fail === 0 && errors.length === 0 ? 0 : 1);
})();
