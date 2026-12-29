# Tahanan: Cozy Mom Life 🏡

**Tahanan: Cozy Mom Life** is a warm, nostalgic '90s Filipino pastel cozy life-simulation game built with Flutter for **Android phones** and **MacBook / desktop browsers**. Step into Maya's tsinelas as you care for toddler Milo, pack *baon* for Paolo's 8:00 AM–5:00 PM workday, cook Pinoy comfort dishes, shop at the walkable *Palengke*, decorate six sunlit rooms with live preview, and unwind with satisfying ASMR fridge restocking or a Pomodoro **Zen Desk Companion**.

**100% Offline • Zero Forced Ads • Zero Fail States**

---

## Live Links

| Platform | Link |
| :--- | :--- |
| **Web Preview (MacBook / Browser)** | https://mark-ai-0420.github.io/tahanan-cozy-mom/ |
| **Android APK (Direct Download, v4.0.0)** | https://mark-ai-0420.github.io/tahanan-cozy-mom/downloads/app-release.apk |

> **New to testing on a MacBook?** Start with [Testing & MacBook Setup](docs/TESTING_AND_MACBOOK_SETUP.md) for zero-install browser play or one-command Android emulator setup.

---

## Highlights

- **6 Unlockable Rooms across 3 House Tiers**: *Bahay Maliit* (Living, Kitchen, Bedroom) → *Tahanang Maaliwalas* (+Laundry, Nursery) → *Pangarap na Tahanan* (+Balcony).
- **Rich Filipino Home Catalog**: 36 pastel furniture items, 12 wallpapers & floorings, 10 gameplay-boosting appliances (including the *Robo-Walis Helper* & *Cozy Mom Laptop*), 14 nutritious *Pinggang Pinoy* recipes, and 24 *Palengke* grocery items.
- **TikTok-Style ASMR Restocking (v4.0)**: 12 organizer containers across **Freezer**, **Fridge**, and **Pantry**, plus a starter unpacked grocery bag ready to sort on Day 1.
- **Illustrated Item Sprites (v4.0)**: 76/76 `256×256` RGBA sprites bundled offline in `assets/images/items/` (**58** AI-generated watercolor + **18** matching pastel storybook groceries).
- **Dual-Platform Layout**: Portrait mobile layout (`< 840px`) for Android phones and a responsive side-by-side **Desk Companion + Zen Focus Mode** (`>= 840px`) for MacBooks and wide browsers.
- **Play Your Way**: Switch anytime between **Playable Days** (~6-minute cozy days) and **Cozy Check-In** (real-clock 2–3×/day check-ins with a *Welcome Back* recap).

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
| **Persistence** | `shared_preferences` (`^2.3.2`) | Atomic dual-key local save (`tahanan_save_v1` + backup) |
| **Audio** | `audioplayers` (`^6.1.0`) | Safe offline playback of 8 synthesized F-major pentatonic WAVs |
| **Icons & Lints** | `cupertino_icons` (`^1.0.8`), `flutter_lints` (`^6.0.0`) | Static analysis with `flutter analyze` |

---

## Documentation Index

| Document | Purpose |
| :--- | :--- |
| [Game Design & Direction](docs/GAME_DESIGN_AND_DIRECTION.md) | Vision, 5 design pillars, `CozyPalette` hex codes, Capiz/lamp lighting, chibi rules, audio design, dual-platform UX, and asset/versioning pipeline |
| [Features Implemented](docs/FEATURES_IMPLEMENTED.md) | Complete version-grouped feature matrix (`v1.0.0`–`v4.0.0`) with exact item counts and source file paths |
| [Changelog](docs/CHANGELOG.md) | Semantic Keep-a-Changelog release history from `v1.0.0` MVP through `v4.0.0` |
| [Roadmap & Improvements](docs/ROADMAP_AND_IMPROVEMENTS.md) | Prioritized upgrade backlog for `v4.1`, `v4.2`, `v5.0` (seasonal Filipino events), and `v6.0` (cloud sync & Play Store) |
| [Testing & MacBook Setup](docs/TESTING_AND_MACBOOK_SETUP.md) | Plain-language MacBook testing guide (Browser, Automated Emulator, Android Studio) and QA feedback checklist |
| [setup_mac_android_emulator.sh](scripts/setup_mac_android_emulator.sh) | Idempotent macOS script installing SDK/emulator, creating `TahananPhone`, and launching the APK |

---

## Project Layout

```text
tahanan_cozy_mom/
├── android/                  # Android config (applicationId com.tahanan.cozymom, minSdk 24, targetSdk 35)
├── assets/
│   ├── audio/                # 8 synthesized PCM WAV files (Rhodes/marimba F-major pentatonic)
│   └── images/
│       ├── hero_banner.png   # Title illustration (1280×720)
│       ├── icon.png          # App icon (512×512)
│       └── items/            # 76 RGBA sprites (256×256): 58 AI watercolor + 18 pastel groceries
├── docs/                     # Design, features, changelog, roadmap, and MacBook setup guides
├── lib/
│   ├── app.dart              # App root, theme, lifecycle observer, splash screen
│   ├── audio/                # CozyAudioService (defensive audioplayers wrapper)
│   ├── data/                 # Static catalogs (furniture, appliances, groceries, recipes, dialogues)
│   ├── models/               # Immutable state & domain models (incl. v4 storage_models.dart)
│   ├── rendering/            # Isometric math, lighting overlay, painters, actors, particles
│   ├── screens/              # Home, title, cooking, chores, decor, grocery, outing, laptop, phone, settings
│   ├── state/                # SaveRepository & GameController (ChangeNotifier)
│   └── widgets/              # Shared cozy UI components & Focus Desk Companion
├── scripts/
│   └── setup_mac_android_emulator.sh
└── test/                     # Unit, rendering, desktop responsive, and screen widget tests
```
