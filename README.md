# Tahanan: Cozy Mom Life 🏡

**Tahanan: Cozy Mom Life** is a warm, nostalgic '90s Filipino pastel cozy life-simulation game built with Flutter for **Android phones** and **MacBook / desktop browsers**. Step into Maya's tsinelas as you care for toddler Milo, pack *baon* for Paolo's 8:00 AM–5:00 PM workday, cook Pinoy comfort dishes, shop at the walkable *Palengke*, decorate six sunlit rooms with live preview, and unwind with satisfying ASMR fridge restocking or a Pomodoro **Zen Desk Companion**.

**100% Offline • Zero Forced Ads • Zero Fail States**

---

## Live Links

| Platform | Link |
| :--- | :--- |
| **Web Preview (MacBook / Browser)** | https://mark-ai-0420.github.io/tahanan-cozy-mom/ |
| **Android APK (Direct Download)** | https://mark-ai-0420.github.io/tahanan-cozy-mom/downloads/app-release.apk |

> **New to testing on a MacBook?** Start with [Testing & MacBook Setup](docs/TESTING_AND_MACBOOK_SETUP.md) for zero-install browser play or one-command Android emulator setup.

---

## Highlights

- **6 Unlockable Rooms across 3 House Tiers**: *Bahay Maliit* (Living, Kitchen, Bedroom) → *Tahanang Maaliwalas* (+Laundry, Nursery; `₱8,500`, `Lv.3`) → *Pangarap na Tahanan* (+Balcony; `₱16,500`, `Lv.5`).
- **Rich Filipino Home Catalog & Balanced Economy (v5.0)**: 36 pastel furniture items, 12 wallpapers & floorings, 10 gameplay-boosting appliances (with 50% trade-in rebates toward *Robo-Walis* & *Smart Washer-Dryer*), 14 nutritious *Pinggang Pinoy* recipes (`nutritionScore` `54–71`), 24 *Palengke* groceries, `₱2,200` starter budget, and a decoupled *alkansya* savings jar (`₱600 / ₱3,200`).
- **76 / 76 AI Watercolor Storybook Sprites (v5.0)**: Complete `256×256` RGBA sprite set bundled offline in `assets/images/items/`—all 18 remaining grocery sprites upgraded to AI-generated pastel watercolor in v5.0.0 (**zero fallback sprites remain**).
- **15 Offline Synthesized WAV Clips & Cozy Weather (v5.0)**: Original 8 F-major pentatonic Rhodes/marimba tracks plus 7 new ASMR/ambient loops (`ambient_rain`, `ambient_birds`, `ambient_crickets`, `fridge_pop`, `egg_roll`, `paper_stamp`, `wood_thud`), driven by a 4-voice SFX pool, dedicated ambient loop channel, and `sunny` / `breezy` / `rainy` weather.
- **TikTok-Style ASMR Restocking & Living Animations (v5.0)**: 12 organizer containers across **Freezer**, **Fridge**, and **Pantry**, rolling 10-slot egg tray, turntable spin, 6×6 A* pathfinding, 17 character poses, post-`drawQueue` speech bubbles, ceiling pendant canopy sway, dish-aware cooking, and distinct chore minigames.
- **Dual-Platform Layout & Focus Companion**: Portrait mobile layout (`< 840px`, 6-tab dock) for Android phones and a responsive side-by-side **Desk Companion + Zen Focus Mode** (`>= 840px`, clean `isDocked` headers, 4/day focus claims gated at ≥ 50% elapsed) for MacBooks and wide browsers.
- **Play Your Way**: Switch anytime between **Playable Days** (`~6 min/day at 1×`, `1× / 2× / 3×` speed cycle, pause anytime) and **Cozy Check-In** (real-clock 2–3×/day check-ins with a *Welcome Back* recap).

---

## Quick Start

### Prerequisites
- Flutter `3.50.0` (stable) / Dart `3.14.0`
- For Android builds: Android SDK (`compileSdk` / API 35+, `minSdk 24`), Java 17+

### Install Dependencies
```bash
flutter pub get
```

### Run on Web (MacBook / Browser)
```bash
# Development server
flutter run -d chrome

# Production web build
flutter build web --release
```

### Build Android APK
```bash
# Debug APK
flutter build apk --debug

# Release APK (output: build/app/outputs/flutter-apk/app-release.apk)
flutter build apk --release
```

> Release Android builds omit `android.permission.INTERNET` so the game remains strictly offline.

### Analyze & Test
```bash
flutter analyze
flutter test --reporter expanded
```

### One-Command MacBook Android Emulator
On macOS (Apple Silicon `arm64` or Intel `x86_64`), launch a fresh Pixel 7 API 35 emulator and auto-install the latest release APK:
```bash
bash scripts/setup_mac_android_emulator.sh
```
Or pass a local APK build:
```bash
bash scripts/setup_mac_android_emulator.sh build/app/outputs/flutter-apk/app-release.apk
```

---

## Tech Stack

| Layer | Technology | Notes |
| :--- | :--- | :--- |
| **Framework** | Flutter `3.50` (`3.50.0` stable) | Single codebase targeting Android (`com.tahanan.cozymom`) & Web |
| **Language** | Dart `3.14` (`sdk: ^3.14.0`) | Immutable models with defensive `fromJson` / `copyWith` |
| **Design System** | `material_ui` (`^1.1.0`) | Shared warm pastel `CozyPalette` tokens & custom painters |
| **Persistence** | `shared_preferences` (`^2.3.2`) | Atomic dual-key local save (`tahanan_save_v1` + backup, Future queue mutex) |
| **Audio** | `audioplayers` (`^6.1.0`) | 4-voice SFX pool + ambient loop channel for 15 offline synthesized WAVs + gesture BGM retry |
| **Icons & Lints** | `cupertino_icons` (`^1.0.8`), `flutter_lints` (`^6.0.0`) | Static analysis with `flutter analyze` |

---

## Documentation Index

| Document | Purpose |
| :--- | :--- |
| [Game Design & Direction](docs/GAME_DESIGN_AND_DIRECTION.md) | Vision, 5 design pillars, `CozyPalette` hex codes, lighting/weather, chibi/A* rules, 15-WAV audio design, dual-platform UX, and 76/76 AI watercolor asset pipeline |
| [Features Implemented](docs/FEATURES_IMPLEMENTED.md) | Complete version-grouped feature matrix (`v1.0.0`–`v5.0.0`) with exact item counts, rebalanced economy numbers, and source file paths |
| [Changelog](docs/CHANGELOG.md) | Semantic Keep-a-Changelog release history from `v1.0.0` MVP through `v5.0.0` |
| [Roadmap & Improvements](docs/ROADMAP_AND_IMPROVEMENTS.md) | Prioritized upgrade backlog for `v5.1` (tactile polish), `v5.2` (depth & storytelling), seasonal Filipino events, and `v6.0` (cloud sync & Play Store) |
| [Testing & MacBook Setup](docs/TESTING_AND_MACBOOK_SETUP.md) | Plain-language MacBook testing guide (Browser, Automated Emulator, Android Studio) and v5.0.0 QA feedback checklist |
| [setup_mac_android_emulator.sh](scripts/setup_mac_android_emulator.sh) | Idempotent macOS script installing SDK/emulator, creating `TahananPhone`, and launching the APK |

---

## Project Layout

```text
tahanan_cozy_mom/
├── android/                  # Android config (applicationId com.tahanan.cozymom, minSdk 24, targetSdk 35)
├── assets/
│   ├── audio/                # 15 offline synthesized WAVs (8 Rhodes/marimba + 7 ASMR/ambient loops)
│   └── images/
│       ├── hero_banner.png   # Title illustration (1280×720)
│       ├── icon.png          # App icon (512×512)
│       └── items/            # 76 / 76 AI-generated watercolor RGBA sprites (256×256)
├── docs/                     # Design, features, changelog, roadmap, and MacBook setup guides
├── lib/
│   ├── app.dart              # App root, theme, lifecycle observer, first-gesture BGM retry
│   ├── audio/                # CozyAudioService (4-voice SFX pool + ambient loop channel)
│   ├── data/                 # Static catalogs (furniture, appliances, groceries, recipes, dialogues)
│   ├── models/               # Immutable state & domain models (incl. storage_models.dart, WeatherKind)
│   ├── rendering/            # Isometric math, A* actors, pendant canopy, weather/lighting, particles
│   ├── screens/              # Home, title, cooking, fridge restock, chores, decor, outing, laptop, phone, settings
│   ├── state/                # SaveRepository (queued dual-key save) & GameController
│   └── widgets/              # Shared cozy UI components & Focus Desk Companion
├── scripts/
│   └── setup_mac_android_emulator.sh
└── test/                     # Unit, rendering, desktop responsive, v4/v5 feature, and screen widget tests
```
