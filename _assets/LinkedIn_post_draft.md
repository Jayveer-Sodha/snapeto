# LinkedIn post draft — Snapeto v1

(Fill in real numbers + screenshot links after the build is done.)

---

This weekend I built **Snapeto** — a fully offline food tracker for Indian cuisine.

Snap a photo of your meal → on-device AI recognises the dish → quick checkboxes adjust for home vs restaurant, oil level, ghee → macros logged to a local SQLite database.

No cloud. No accounts. No subscription. No API keys.

**The stack:**
- Flutter (Android first, iOS next weekend)
- Google's Gemma 4 E2B running on-device via MediaPipe LLM Inference
- 85 hand-curated Indian dishes with macro tables
- Portion + preparation multipliers
- SQLite for the meal log

**Why this exists:** existing food trackers are built for western cuisine. MyFitnessPal can't tell a dal makhani from a dal tadka. Cal AI gets confused by a thali. Indian food is the test case nobody passes — so I made one that does.

**Why offline:** privacy. Your food log is some of the most personal data there is. Nothing about what you eat needs to leave your phone.

**Cost to run:** zero. Forever.

This is part of my new `#WeekendBuild` series — every Saturday + Sunday I build something useful and ship it open-source. Code is PolyForm Noncommercial — use it, learn from it, fork it, just don't resell it.

Next weekend: porting it to iOS + swapping Gemma for Liquid AI's LFM2.5-VL (450 MB instead of 2.5 GB). Follow along.

Repo: [link]
Screenshots: [link]

#OpenSource #OnDeviceAI #Flutter #Gemma #BuildInPublic
