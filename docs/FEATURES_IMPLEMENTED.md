# Features Implemented — Tahanan: Cozy Mom Life

Living inventory of every shipped feature organized by version milestone, verified against exact catalog counts and source file paths inside this repository.

---

## Summary Counts Snapshot

| Category | Count | Source of Truth |
| :--- | :---: | :--- |
| **Rooms** | **6** | `RoomId` (`lib/models/room_models.dart`) |
| **House Tiers** | **3** | `HouseTier` (`lib/models/room_models.dart`) |
| **Furniture Items** | **36** | `FurnitureCatalog.all` (`lib/data/furniture_catalog.dart`) |
| **Surfaces (Wallpapers + Floorings)** | **12** (6 + 6) | `FurnitureCatalog.wallpapers` / `floorings` (`lib/data/furniture_catalog.dart`) |
| **Decor Themes** | **3** | `DecorTheme` (`lib/models/room_models.dart`) |
| **Appliances** | **10** | `AppliancesCatalog.all` (`lib/data/appliances_catalog.dart`) |
| **Recipes (*Pinggang Pinoy*)** | **14** | `RecipesCatalog.all` (`lib/data/recipes_catalog.dart`) |
| **Groceries** | **24** | `GroceryCatalog.all` (`lib/data/grocery_catalog.dart`) |
| **Chore Types** | **6** | `ChoreType` (`lib/models/chore_models.dart`) |
| **Bill Types** | **5** (4 starter bills) | `BillType` (`lib/models/finance_models.dart`), `GameState.initial` (`lib/models/game_state.dart`) |
| **Date Themes** | **4** | `DateTheme` (`lib/models/phone_models.dart`) |
| **Toddler Milestones** | **6** | `DialogueCatalog.toddlerMilestones` (`lib/data/dialogue_catalog.dart`) |
| **TikTok Storage Containers** | **12** (3 zones) | `HomeStorageState.initial` (`lib/models/storage_models.dart`) |
| **Illustrated Item PNG Sprites** | **76/76** (`256×256` RGBA: **58** AI-generated watercolor + **18** matching pastel storybook groceries) | `assets/images/items/*.png` (declared in `pubspec.yaml`) |
| **Synthesized Audio WAV Files** | **8** | `assets/audio/*.wav` (`lib/audio/cozy_audio_service.dart`) |
| **Outing Destinations / Vendors** | **2** worlds (**9** stalls + 2 exits) | `OutingWorldCatalog` (`lib/rendering/outing_world_painter.dart`) |

---

## `v1.0.0` — MVP Cozy House, Kitchen, Life Apps & Offline Android APK

| Feature | Status | Details | Primary Source Files |
| :--- | :---: | :--- | :--- |
| **Offline Flutter Scaffold** | Implemented | `com.tahanan.cozymom`, `minSdk 24`, `targetSdk 35`, portrait phone orientation, zero internet permission in release APK | `pubspec.yaml`, `android/app/build.gradle.kts`, `android/app/src/main/AndroidManifest.xml`, `lib/main.dart`, `lib/app.dart` |
| **6 Rooms / 3 House Tiers** | Implemented | *Bahay Maliit* (`₱0`, Lv1: Living, Kitchen, Bedroom), *Tahanang Maaliwalas* (`₱6,500`, Lv2: +Laundry, Nursery), *Pangarap na Tahanan* (`₱14,000`, Lv3: +Balcony) | `lib/models/room_models.dart`, `lib/screens/home_screen.dart` |
| **6×6 Isometric Room Renderer** | Implemented | Projection math, inverse hit-testing, depth-sorted furniture/actors, walls, baseboards, capiz window, and tap particles | `lib/rendering/iso_math.dart`, `lib/rendering/isometric_room_painter.dart`, `lib/rendering/furniture_painter.dart`, `lib/rendering/particle_system.dart`, `lib/rendering/room_viewport.dart` |
| **36 Furniture Items & 12 Surfaces** | Implemented | Living (11), Kitchen (7), Bedroom (6), Laundry (4), Nursery (4), Balcony (4); 3 themes (*Filipino Rattan*, *Pastel Japandi*, *Soft Cottagecore*); 6 wallpapers + 6 floorings; 8 categories | `lib/data/furniture_catalog.dart`, `lib/screens/decor_shop_sheet.dart` |
| **Live Preview & Tap-Then-Place** | Implemented | Shimmering preview ghost for furniture & surfaces before purchasing; place, move, rotate, and store items on the `6×6` grid | `lib/state/game_controller.dart`, `lib/screens/decor_shop_sheet.dart`, `lib/rendering/isometric_room_painter.dart` |
| **10 Gameplay-Boosting Appliances** | Implemented | `rice_cooker` (`₱1,500`), `blender` (`₱1,800`), `twin_tub_washer` (`₱2,400`), `stick_vacuum` (`₱2,200`), `air_fryer` (`₱2,800`), `cozy_laptop` (`₱3,200`, unlocks Laptop hub), `dishwasher` (`₱4,800`), `smart_fridge` (`₱5,200`), `robo_walis` (`₱5,800`, auto-clean), `smart_washer_dryer` (`₱6,500`) | `lib/data/appliances_catalog.dart`, `lib/models/chore_models.dart`, `lib/state/game_controller.dart` |
| **14 *Pinggang Pinoy* Recipes** | Implemented | Go/Grow/Glow nutrition tags, quality tiers (`warm`, `delicious`, `masterpiece`), toddler serving, husband *baon* packing, and family dinners | `lib/data/recipes_catalog.dart`, `lib/models/recipe_models.dart`, `lib/screens/cooking_screen.dart` |
| **24 *Palengke* Groceries & Daily Deals** | Implemented | Produce (9), Protein & Seafood (8), Pantry Staples (6), Household (1) priced `₱25–₱240`, plus 3 rotating 25%-off daily deals | `lib/data/grocery_catalog.dart`, `lib/models/finance_models.dart`, `lib/screens/grocery_screen.dart` |
| **Mom's Laptop / Budget Notebook** | Implemented | Bills (`Electricity`, `Water`, `Wi-Fi`, `Rent`, `Toddler Supplies`) with auto-pay & on-time streak, transaction ledger, category chart, savings goal, pinned recipes grocery list | `lib/screens/laptop_screen.dart`, `lib/models/finance_models.dart` |
| **Cozy Smartphone & Relationships** | Implemented | 5 rotating incoming husband call scripts, 4 outgoing actions (incl. *pabili* delivery), chats with **Lola Ising**, **Ate Tess**, and **Tita Nene**, 4 date themes with cutscenes, Polaroid Family Memories | `lib/screens/phone_screen.dart`, `lib/models/phone_models.dart`, `lib/data/dialogue_catalog.dart` |
| **Toddler Care & Daily Loop** | Implemented | 4 cozy meters (tummy, nutrition, freshness, joy), play/bathe/nap actions, 6 milestones, Mom XP/levels, *Kape Break* zero-fail recovery, 3 daily quests, `DaySummaryDialog` | `lib/models/toddler_models.dart`, `lib/models/game_state.dart`, `lib/screens/chore_minigames.dart`, `lib/screens/day_summary_dialog.dart` |
| **Atomic Dual-Key Save & Audio** | Implemented | `tahanan_save_v1` + `tahanan_save_v1_backup` with self-healing backup recovery; 8 synthesized F-major pentatonic WAVs wrapped defensively in `CozyAudioService` | `lib/state/save_repository.dart`, `lib/audio/cozy_audio_service.dart`, `assets/audio/*.wav` |
| **Onboarding, Settings & Artwork** | Implemented | Family naming, 4 Mom outfit swatches, BGM/SFX toggles & volume sliders, `nightWarmth` (`0.5–1.0`), generated `hero_banner.png`, `icon.png`, Android mipmaps | `lib/screens/title_screen.dart`, `lib/screens/settings_dialog.dart`, `lib/widgets/cozy_widgets.dart`, `assets/images/hero_banner.png`, `assets/images/icon.png` |

---

## `v2.0.0` — Living Tahanan, Night Lighting & Walkable Outings

| Feature | Status | Details | Primary Source Files |
| :--- | :---: | :--- | :--- |
| **Expressive '90s Filipino Chibis** | Implemented | Redesigned Maya, Milo, and Paolo with cozy *tsinelas*, hair sheen, animated limbs, speech bubbles, 10 `CharacterPose` states, and 5 `ToddlerPose` states | `lib/rendering/character_painter.dart` |
| **Autonomous Movement & Task Poses** | Implemented | Maya walks smoothly across the isometric floor to sit on the couch (Phone), sit at the desk (Notes/Laptop), stand at the stove (Cooking), water plants, do chores, or leave through the front door | `lib/rendering/room_actor_controller.dart`, `lib/rendering/room_viewport.dart` |
| **8:00 AM–5:00 PM Husband Commute** | Implemented | `HusbandActivity` lifecycle (`morningHome` → `leavingForWork` → `atWork` → `returningHome` → `eveningHome`); Paolo is home `<= 8:04 AM` and `>= 4:55 PM` with 5:00 PM *pabili* deliveries | `lib/models/room_models.dart`, `lib/rendering/character_painter.dart`, `lib/state/game_controller.dart` |
| **Darkened Lamp-Lit Nights** | Implemented | Capiz morning sun kiss, golden mango sunset wash, deepened indigo twilight veil (`max alpha 0.58`) using `saveLayer` + `BlendMode.dstOut` lamp cutouts, and per-lamp on/off `lampOverrides` | `lib/rendering/lighting_overlay.dart`, `lib/models/game_state.dart` |
| **Animated Cooking & Chore Stages** | Implemented | Animated stove stage with flying ingredients during cooking; animated chore minigame canvas; added **Water Potted Plants** (`ChoreType.waterPlants`) & daily tracking (`wateredPlantIdsToday`) | `lib/screens/cooking_screen.dart`, `lib/screens/chore_minigames.dart`, `lib/models/chore_models.dart` |
| **Travel Loading Screen** | Implemented | Cozy animated jeepney/travel illustration with destination-tailored tips between Home, *Palengke*, and Appliance Store | `lib/screens/travel_loading_screen.dart`, `lib/rendering/outing_world_painter.dart` |
| **Walkable *Palengke* & Appliance Store** | Implemented | `8×8` isometric outdoor worlds: **Palengke** (`Ate Rosa`, `Aling Nena`, `Mang Jun`, `Kuya Ben`, `Tita Liza`, `Jeepney Stop`) and **Appliance Store** (`Ate Maris`, `Kuya Rico`, `Mia`, `Tita Cora`, `Exit Arch`) | `lib/screens/outing_world_screen.dart`, `lib/rendering/outing_world_painter.dart` |

---

## `v3.0.0` — MacBook Split Companion, Zen Focus & Cozy Check-In

| Feature | Status | Details | Primary Source Files |
| :--- | :---: | :--- | :--- |
| **MacBook / Desktop Split Companion** | Implemented | Responsive breakpoint `HomeScreen.desktopBreakpoint = 840.0`: live home + 7-tab dock on left, framed `380–440px` right panel with isolated nested `Navigator` using non-modal `_DockedPanelRoute` | `lib/screens/home_screen.dart`, `lib/widgets/cozy_focus_companion.dart` |
| **Zen Focus Pomodoro Mode** | Implemented | `CozyFocusTimerController` (`15 / 25 / 45` min presets, default `25`), full-bleed serene room view, floating `ZenFocusOverlayBar`, persistent `focusSessionsCompleted` counter (`Focus: X`), headphones HUD toggle (desktop & mobile) | `lib/widgets/cozy_focus_companion.dart`, `lib/screens/home_screen.dart`, `lib/models/game_state.dart` |
| **Real-Time Cozy Check-In Mode** | Implemented | `GamePacingMode` (`playableDays` vs `cozyCheckIn`), `lastActiveEpochMs` wall-clock sync, `AwaySummaryData`, `WelcomeBackDialog` (with accurate cross-midnight `energyBeforeAway` delta), `Live · Next` HUD skip chip, Settings `Daily Pace` picker | `lib/models/game_state.dart`, `lib/state/game_controller.dart`, `lib/widgets/cozy_focus_companion.dart`, `lib/screens/settings_dialog.dart`, `lib/screens/title_screen.dart` |
| **Wide Desktop Outings & Title Screen** | Implemented | 2-column desktop `TitleScreen`; wide `OutingWorldScreen` (`58%` walkable world + `400px` framed vendor picker & checkout card) | `lib/screens/title_screen.dart`, `lib/screens/outing_world_screen.dart` |
| **Desktop Responsive & Semantics Tests** | Implemented | Unit & widget tests verifying Pomodoro logic, split docking, Live Preview persistence, zero `BlockSemantics` regressions, wide outings, `WelcomeBackDialog`, and `360×780` mobile layout | `test/screens/desktop_responsive_test.dart` |

---

## `v4.0.0` — Watercolor Assets, Home Inventory & TikTok ASMR Restocking

| Feature | Status | Details | Primary Source Files |
| :--- | :---: | :--- | :--- |
| **76/76 Illustrated Item PNG Sprites** | Implemented | **58** AI-generated watercolor sprites (11 '90s Filipino pastel watercolor/gouache sheets sliced via corner-seeded BFS flood-fill into `256×256` RGBA PNGs: plants, appliances, furniture, lamps, TikTok storage containers, and 6 produce) + **18** matching pastel storybook grocery sprites (4× supersampled RGBA matching the watercolor sheets, rendered after image-gen quota cooldown on sheets 12–14) | `assets/images/items/*.png`, `pubspec.yaml` |
| **12 TikTok Storage Containers** | Implemented | 3 zones (`StorageZone`: **Freezer** 3, **Fridge** 5, **Pantry** 4): 10 starter-unlocked + 2 unlockable (`freezer_flex_bin` ₱450, `pantry_turntable` ₱550), starter `unpackedBag` (`eggs: 2`, `malunggay: 1`, `milk: 1`, `mango: 1`), `neatnessScore` (`0..100`) | `lib/models/storage_models.dart`, `lib/models/models.dart`, `lib/models/game_state.dart` |
| **ASMR Restocking & Bonus Loop** | Implemented | Free placement anywhere (never blocked) + `"Perfect Chill!"` ideal-zone feedback, `moveStorageItem`, `removeStorageItem`, `buyStorageContainer`, `autoOrganizeStorage`, Restock Bonus (`+₱80`, `+25 XP`), `"ASMR Ref Restocked! 🧊"` memory; grocery purchases & 5:00 PM deliveries feed both `pantry` and `unpackedBag` | `lib/state/game_controller.dart`, `test/state/game_controller_test.dart` |
| **Owned Home Inventory Placement** | Implemented | `placedCountForItem`, `unplacedOwnedFurnitureIds`, `unplacedOwnedApplianceIds`, and `placeOwnedFurniture` supporting ownership checks, auto-appliance detection, and open-cell placement across unlocked rooms | `lib/state/game_controller.dart`, `test/state/game_controller_test.dart` |
| **Backward-Compatible v3 → v4 Migration** | Implemented | Saves missing the `storage` JSON key seamlessly initialize `HomeStorageState.initial()` | `lib/models/game_state.dart`, `test/state/game_controller_test.dart` |
| **Docs Suite & MacBook Emulator Script** | Implemented | Rewritten `README.md`, 5 structured `docs/*.md` guides, and idempotent macOS emulator launcher (`arm64-v8a` / `x86_64`) | `README.md`, `docs/*.md`, `scripts/setup_mac_android_emulator.sh` |
| **Live GitHub Pages Web Deployment** | Implemented | Public browser preview hosted at https://mark-ai-0420.github.io/tahanan-cozy-mom/ | GitHub Pages (`build/web`) |

---

## Test Suite Overview

| Test File | Focus |
| :--- | :--- |
| `test/state/game_controller_test.dart` | Simulation engine, clock/rollover, appliances, cooking, bills, phone/dates, atomic save/backup recovery, cross-midnight check-in, v4 home inventory & TikTok storage |
| `test/rendering/isometric_math_test.dart` | Isometric projection round-trip, depth sorting, `RoomViewport` smoke render |
| `test/screens/gameplay_screens_test.dart` | Home, cooking, chores, toddler care, decor shop live preview |
| `test/screens/life_apps_test.dart` | Laptop budget hub, grocery planner, smartphone, settings pacing mode |
| `test/screens/desktop_responsive_test.dart` | `CozyFocusTimerController`, desktop split view, semantics visibility, Zen View, `WelcomeBackDialog`, wide outings, mobile regression |
| `test/widget_test.dart` | App root boot & onboarding flow |
