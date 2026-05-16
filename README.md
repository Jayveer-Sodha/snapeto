# Snapeto

**Snap your food. See your macros. 100% offline. Free forever.**

Snapeto is a fully on-device food tracker built for Indian cuisine. Take a photo of your meal — the app recognises the dish, estimates the portion, asks two quick questions, and logs accurate macros. No cloud calls. No accounts. No subscription. Your data stays on your phone.

Built in a weekend as part of a `#WeekendBuild` series. PolyForm Noncommercial licence — free to use, learn from, and modify; not for resale.

## How it works

1. **Snap** — open the camera and capture what you're about to eat.
2. **Recognise** — on-device Gemma 4 E2B (vision-capable, ~2.5 GB) identifies the dish and estimates portion size.
3. **Refine** — three quick checkboxes (home or restaurant, oil level, ghee on top) adjust macros to your specific plate.
4. **Log** — meal is stored in a local SQLite database. Daily totals + 7-day chart on the home screen.
5. **Track** — profile screen captures age, sex, weight, height, activity level, and goal. Daily target macros are computed and shown against intake.

Everything runs offline after the model downloads once on first launch.

## Stack

- **Flutter** (Android first, iOS coming next weekend)
- **flutter_gemma** wraps Google's MediaPipe LLM Inference API for on-device Gemma 4
- **sqflite** for the meal log
- **fl_chart** for the weekly chart
- **camera** plugin for capture
- A hand-curated macros table of 85 common Indian dishes
- A prompt that forces strict JSON output from the model

## Requirements

- Android 9 (API 28) or higher
- 6 GB RAM recommended (4 GB will work but inference takes 5–10 s)
- ~3 GB free storage for the model
- Camera

## Install (developers)

```bash
git clone <repo-url>
cd Snapeto
flutter pub get
flutter run --release
```

On first launch the app downloads the Gemma 4 E2B model (~2.5 GB). Use WiFi.

## Project status

This is a weekend creative project. Macros are approximate — sourced from IFCT 2017, USDA, and INDB. Do not use Snapeto for medical decisions or strict diet planning without consulting a registered dietitian.

## Licence

PolyForm Noncommercial 1.0.0. See `LICENSE`. Free for personal, educational, research, and open-source contributions. Commercial use, paid hosting, or resale is not permitted. Contact the author for a commercial licence.

## Author

Jayveer Sodha — built as part of the weekend builders series.
