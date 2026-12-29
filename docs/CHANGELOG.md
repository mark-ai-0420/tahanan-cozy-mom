# Changelog — Tahanan: Cozy Mom Life

All notable feature generations and changes for **Tahanan: Cozy Mom Life** are documented here following [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

> **Build Metadata Note**: `pubspec.yaml` currently carries `version: 1.0.0+1` (Android `versionName: 1.0.0`, `versionCode: 1`). Milestone versions below (`v1.0.0`–`v4.0.0`) track the major feature generations shipped in this repository.

---

## [v4.0.0] — 2026-12-29

### Added
- **76/76 Illustrated Item PNG Sprites (`assets/images/items/`)**: Shipped a complete `256×256` RGBA sprite set consisting of **58 AI-generated watercolor sprites** (11 sliced '90s Filipino pastel watercolor/gouache sheets covering all plants, appliances, furniture, lamps, TikTok storage containers, and 6 produce items) plus **18 matching pastel storybook grocery sprites** (4× supersampled RGBA matching the watercolor sheets, rendered after image-generation quota hit its 5-hour cooldown on sheets 12–14).
- **TikTok-Style ASMR Fridge, Freezer & Pantry Restocking**: Added `lib/models/storage_models.dart` (`StorageZone`, `ContainerKind`, `StorageContainerSlot`, `HomeStorageState`) with **12 organizer containers** across Freezer (3), Refrigerator (5), and Pantry (4), including 2 unlockable organizers (`freezer_flex_bin` ₱450, `pantry_turntable` ₱550), a starter unpacked bag (`eggs`, `malunggay`, `milk`, `mango`) for Day 1 restocking, neatness scoring, free vs. ideal placement, auto-organize helper, Restock Bonus (`+₱80`, `+25 XP`), and the `"ASMR Ref Restocked! 🧊"` family memory.
- **Owned Home Inventory Placement**: Added `placedCountForItem`, `unplacedOwnedFurnitureIds`, `unplacedOwnedApplianceIds`, and `placeOwnedFurniture` in `GameController` so purchased or stored furniture and appliances can be re-placed directly into unlocked rooms with ownership validation.
- **Backward-Compatible Save Migration**: Added `GameState.storage` with default `HomeStorageState.initial()` fallback so existing v3 saves load seamlessly without data loss.
- **Project Documentation Suite**: Rewrote `README.md` and added `docs/GAME_DESIGN_AND_DIRECTION.md`, `docs/FEATURES_IMPLEMENTED.md`, `docs/CHANGELOG.md`, `docs/ROADMAP_AND_IMPROVEMENTS.md`, and `docs/TESTING_AND_MACBOOK_SETUP.md`.
- **MacBook Android Emulator Automation**: Added `scripts/setup_mac_android_emulator.sh` (`chmod +x`) supporting Apple Silicon (`arm64-v8a`) and Intel (`x86_64`) Macs to install SDK tooling, create the `TahananPhone` Pixel 7 API 35 AVD, download the latest release APK, and launch the app.
- **Live Web Preview Deployment**: Published the responsive web build to GitHub Pages (`https://mark-ai-0420.github.io/tahanan-cozy-mom/`).

### Changed
- `buyGroceryCart` and Paolo's 5:00 PM grocery delivery now populate both `pantry` (preserving full cooking recipe compatibility) and `storage.unpackedBag` (feeding the ASMR restocking loop).

---

## [v3.0.0] — 2026-12-28

### Added
- **MacBook / Desktop Responsive Split Companion** (`HomeScreen.desktopBreakpoint = 840.0`): Side-by-side layout pairing the live isometric home (left pane, 7-tab dock) with a framed right card (`380–440px`) hosting `CozyDeskCompanionPanel`, Phone, Laptop/Notes, Cooking, Decor Shop, Chores, and Toddler Care inside an isolated nested `Navigator`.
- **Zen Focus Pomodoro Mode**: Added `CozyFocusTimerController` (`15`, `25`, `45` minute presets), full-bleed serene room view, floating `ZenFocusOverlayBar`, persistent `focusSessionsCompleted` counter (`Focus: X`), and HUD headphones toggle on both desktop and mobile.
- **Real-Time Cozy Check-In Mode**: Added `GamePacingMode` (`playableDays` vs `cozyCheckIn`), `lastActiveEpochMs` wall-clock tracking, `AwaySummaryData`, `WelcomeBackDialog` catch-up modal, and `Live · Next` HUD skip chip.
- **Wide Outing World Layout**: Updated `OutingWorldScreen` to show a `58%` walkable isometric market beside a `400px` framed stall picker & checkout card at `>= 840px`.
- **Desktop Title & Settings Pacing Picker**: Upgraded `TitleScreen` with a 2-column wide layout and added the `Daily Pace` selector card inside `SettingsDialog`.
- **Responsive Test Suite**: Added `test/screens/desktop_responsive_test.dart` covering Pomodoro timer state, desktop split docking, Zen View, `WelcomeBackDialog`, wide outings, semantics visibility, and mobile regression.

### Fixed
- **Cross-Midnight Energy Recap**: Captured `energyBeforeAway` before `_rolloverDay()` inside `GameController.applyRealTimeCheckIn` so *Welcome Back* accurately displays recovered energy (e.g., `Energy +60`) instead of `Energy +0`.
- **Web Semantics Visibility for Docked Panels**: Replaced `MaterialPageRoute` with a non-modal `_DockedPanelRoute extends OverlayRoute<void>` inside `_buildDesktopRightPane`'s nested `Navigator`, eliminating `BlockSemantics` / extra `scopesRoute` nodes that hid left-pane HUD, dock tabs, and `Back to Companion` controls from Flutter Web accessibility semantics.

---

## [v2.0.0] — 2026-12-28

### Added
- **Living Tahanan Chibi Upgrades**: Upgraded `CharacterPainter` with expressive '90s Filipino chibi proportions, tsinelas, hair sheen, animated limbs, speech bubbles, and richer `CharacterPose` / `ToddlerPose` states (`sittingCouchPhone`, `sittingDeskBudget`, `cooking`, `wateringPlants`, `sweeping`, `laundry`, `carryingBayong`, `playingBlocks`, `huggingPlushie`, `napping`).
- **Room Movement & Actor Controller**: Added `RoomActorController` so Maya walks smoothly to the couch when opening Phone, to the desk when opening Notes/Laptop, to the stove when cooking, and toward chores/plants/front door.
- **8:00 AM–5:00 PM Husband Commute**: Added `HusbandActivity` (`morningHome`, `leavingForWork`, `atWork`, `returningHome`, `eveningHome`) aligned with `CharacterPainter.isHusbandHome(minuteOfDay)` (`<= 8:04 AM` and `>= 4:55 PM`), with 5:00 PM *pabili* deliveries.
- **Darkened Lamp-Lit Nights & Per-Lamp Toggles**: Upgraded `LightingOverlay` with `canvas.saveLayer` + `BlendMode.dstOut` twilight veil cutouts around every lit lamp, Capiz morning sunlight wash, golden mango sunset glow, and player-toggleable `GameState.lampOverrides`.
- **Animated Cooking & Chore Mini-Interactions**: Added interactive animated kitchen stage (`_AnimatedKitchenStage`, flying ingredients) in `cooking_screen.dart` and animated chore stage (`_ChoreVisualStage`) in `chore_minigames.dart`.
- **Travel Loading Screen**: Added `TravelLoadingScreen` with illustrated `TravelScenePainter` scenes and destination-specific Filipino cozy tips.
- **Walkable Isometric *Palengke* & Appliance Store**: Added `OutingWorldScreen` and `OutingWorldPainter` (`8×8` walkable grid) featuring 5 *Palengke* vendors (**Ate Rosa**, **Aling Nena**, **Mang Jun**, **Kuya Ben**, **Tita Liza** + **Jeepney Stop**) and 4 Appliance Store sections (**Ate Maris**, **Kuya Rico**, **Mia**, **Tita Cora** + **Exit Arch**).
- **Water Potted Plants Chore**: Added `ChoreType.waterPlants` and daily plant watering tracker (`wateredPlantIdsToday`).

---

## [v1.0.0] — 2026-12-28

### Added
- **Project Scaffold & Offline Android APK**: Created Flutter `3.50` / Dart `3.14` project (`com.tahanan.cozymom`, `minSdk 24`, `targetSdk 35`, portrait phone orientation, zero internet permission in release builds).
- **Core Cozy House Simulation**: 6 rooms across 3 tiers (*Bahay Maliit*, *Tahanang Maaliwalas*, *Pangarap na Tahanan*), `6×6` isometric room rendering (`IsoMath`, `IsometricRoomPainter`, `FurniturePainter`, `ParticleSystem`, `RoomViewport`), 36 furniture items across 3 decor themes (*Filipino Rattan*, *Pastel Japandi*, *Soft Cottagecore*), 6 wallpapers, 6 floorings, live preview ghosting, tap-then-place/rotate/store, and starter home with warm lamps.
- **14 Nutritious *Pinggang Pinoy* Recipes & 24 Groceries**: Complete catalogs referencing exact ingredient IDs, Go/Grow/Glow tags, meal quality tiers (`warm`, `delicious`, `masterpiece`), rotating daily 25%-off deals, toddler serving, husband *baon* packing, and family dinners.
- **10 Gameplay-Boosting Appliances**: Rice cooker, blender, twin-tub washer, stick vacuum, air fryer, Cozy Mom Laptop, dishwasher, smart fridge, Robo-Walis auto-cleaner, and smart washer-dryer.
- **Laptop OS / Paper Budget Notebook & Smartphone**: Household bills (with auto-pay and on-time streak), transaction ledger, savings goal, pinned recipe grocery planner, incoming/outgoing husband calls (5 incoming scripts, 4 outgoing actions), Lola/neighbor chats (`Lola Ising`, `Ate Tess`, `Tita Nene`), 4 date themes with cutscenes, and Polaroid Family Memories gallery.
- **Toddler Care & Progression**: 4 wellbeing meters (tummy, nutrition, freshness, joy), 6 toddler milestones, Mom XP/levels, *Kape Break* zero-fail energy recovery, 3 daily quests, and end-of-day `DaySummaryDialog`.
- **Atomic Dual-Key Persistence & Synthesized Audio**: `SaveRepository` (`tahanan_save_v1` + backup), `CozyAudioService`, 8 synthesized F-major pentatonic WAV files, generated `hero_banner.png`, `icon.png`, and Android mipmap launcher icons.
- **Unit, Rendering & Widget Tests**: Initial test suites covering `GameController`, `SaveRepository`, `IsoMath`, `RoomViewport`, cooking/chores/decor screens, laptop, and phone apps.
