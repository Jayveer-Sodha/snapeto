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
- **Macros table sourced from the Indian Nutrient Databank (INDB)** — 1,014 recipes, published by Jaacks LM et al. (2024), derived from ICMR-NIN's Indian Food Composition Tables 2017. ([repo](https://github.com/lindsayjaacks/Indian-Nutrient-Databank-INDB-), [paper](https://doi.org/10.1016/j.cdnut.2024.103789))
- A 96-entry alias map maps the colloquial names the vision model returns (`rajma`, `palak_paneer`, `roti`) to the INDB recipe keys (`kidney_bean_curry`, `spinach_paneer`, `chapati_roti`), with a substring fallback for unknowns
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

This is a weekend creative project. Macros are taken directly from the **Indian Nutrient Databank (INDB)** — the most authoritative open recipe-level nutrition database for Indian food, derived from ICMR-NIN's IFCT 2017. Do not use Snapeto for medical decisions or strict diet planning without consulting a registered dietitian.

## Data attribution

Nutrition values are sourced from:

> Jaacks LM, Veluguri D, et al. *Development of an Indian Food Composition Database.* Current Developments in Nutrition. 2024;8(7):103789. doi:[10.1016/j.cdnut.2024.103789](https://doi.org/10.1016/j.cdnut.2024.103789)
>
> Repository: https://github.com/lindsayjaacks/Indian-Nutrient-Databank-INDB-

INDB is built on the **Indian Food Composition Tables 2017** (ICMR-NIN, Hyderabad).

## Licence

PolyForm Noncommercial 1.0.0. See `LICENSE`. Free for personal, educational, research, and open-source contributions. Commercial use, paid hosting, or resale is not permitted. Contact the author for a commercial licence.

## Author

Jayveer Sodha — built as part of the weekend builders series.
