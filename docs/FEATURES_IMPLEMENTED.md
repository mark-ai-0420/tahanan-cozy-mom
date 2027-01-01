# Features Implemented — Tahanan: Cozy Mom Life

Living inventory of every shipped feature organized by version milestone, verified against exact catalog counts and source file paths inside this repository.

---

## Summary Counts Snapshot

| Category | Count | Source of Truth |
| :--- | :---: | :--- |
| **Rooms** | **6** | `RoomId` (`lib/models/room_models.dart`) |
| **House Tiers** | **3** | `HouseTier` (`lib/models/room_models.dart`) — `₱0 / Lv.1`, `₱8,500 / Lv.3`, `₱16,500 / Lv.5` |
| **Furniture Items** | **36** | `FurnitureCatalog.all` (`lib/data/furniture_catalog.dart`) |
| **Surfaces (Wallpapers + Floorings)** | **12** (6 + 6) | `FurnitureCatalog.wallpapers` / `floorings` (`lib/data/furniture_catalog.dart`) |
| **Decor Themes** | **3** | `DecorTheme` (`lib/models/room_models.dart`) |
| **Appliances** | **10** | `AppliancesCatalog.all` (`lib/data/appliances_catalog.dart`) — `Lv.1–7`, 50% trade-ins on upgrades |
| **Recipes (*Pinggang Pinoy*)** | **14** | `RecipesCatalog.all` (`lib/data/recipes_catalog.dart`) — `nutritionScore` `54–71`, `Lv.1–3` |
| **Groceries** | **24** | `GroceryCatalog.all` (`lib/data/grocery_catalog.dart`) |
| **Chore Types** | **6** | `ChoreType` (`lib/models/chore_models.dart`) |
| **Bill Types** | **5** (4 starter bills) | `BillType` (`lib/models/finance_models.dart`), `GameState.initial` (`lib/models/game_state.dart`) |
| **Date Themes** | **4** | `DateTheme` (`lib/models/phone_models.dart`) |
| **Toddler Milestones** | **6** | `DialogueCatalog.toddlerMilestones` (`lib/data/dialogue_catalog.dart`) |
| **Character / Toddler Poses** | **17** / **5** | `CharacterPose` / `ToddlerPose` (`lib/rendering/character_painter.dart`) |
| **Weather Kinds** | **3** | `WeatherKind` (`sunny`, `breezy`, `rainy` — `lib/models/game_state.dart`) |
| **TikTok Storage Containers** | **12** (3 zones) | `HomeStorageState.initial` (`lib/models/storage_models.dart`) |
| **Illustrated Item PNG Sprites** | **76 / 76** AI watercolor (`256×256` RGBA, zero fallbacks) | `assets/images/items/*.png` (`5,327,862 B`, declared in `pubspec.yaml`) |
| **Synthesized Audio WAV Files** | **15** (8 Rhodes/marimba + 7 ASMR/ambient) | `assets/audio/*.wav` (`2,509,514 B`, `lib/audio/cozy_audio_service.dart`) |
| **Outing Destinations / Vendors** | **2** worlds (**9** stalls + 2 exits) | `OutingWorldCatalog` (`lib/rendering/outing_world_painter.dart`) |

---

## `v1.0.0` — MVP Cozy House, Kitchen, Life Apps & Offline Android APK

| Feature | Status | Details | Primary Source Files |
| :--- | :---: | :--- | :--- |
| **Offline Flutter Scaffold** | Implemented | `com.tahanan.cozymom`, `minSdk 24`, `targetSdk 35`, portrait phone orientation, zero internet permission in release APK | `pubspec.yaml`, `android/app/build.gradle.kts`, `android/app/src/main/AndroidManifest.xml`, `lib/main.dart`, `lib/app.dart` |
| **6 Rooms / 3 House Tiers** | Implemented | *Bahay Maliit* (Living, Kitchen, Bedroom), *Tahanang Maaliwalas* (+Laundry, Nursery), *Pangarap na Tahanan* (+Balcony) — rebalanced in `v5.0.0` to `₱0 / Lv.1`, `₱8,500 / Lv.3`, `₱16,500 / Lv.5` | `lib/models/room_models.dart`, `lib/screens/home_screen.dart` |
| **6×6 Isometric Room Renderer** | Implemented | Projection math, inverse hit-testing, depth-sorted furniture/actors, walls, baseboards, capiz window, and tap particles | `lib/rendering/iso_math.dart`, `lib/rendering/isometric_room_painter.dart`, `lib/rendering/furniture_painter.dart`, `lib/rendering/particle_system.dart`, `lib/rendering/room_viewport.dart` |
| **36 Furniture Items & 12 Surfaces** | Implemented | Living (11), Kitchen (7), Bedroom (6), Laundry (4), Nursery (4), Balcony (4); 3 themes (*Filipino Rattan*, *Pastel Japandi*, *Soft Cottagecore*); 6 wallpapers + 6 floorings; 8 categories | `lib/data/furniture_catalog.dart`, `lib/screens/decor_shop_sheet.dart` |
| **Live Preview & Tap-Then-Place** | Implemented | Shimmering preview ghost for furniture & surfaces before purchasing; place, move, rotate, and store items on the `6×6` grid | `lib/state/game_controller.dart`, `lib/screens/decor_shop_sheet.dart`, `lib/rendering/isometric_room_painter.dart` |
| **10 Gameplay-Boosting Appliances** | Implemented | `rice_cooker` (`₱1,500`), `blender` (`₱1,800`), `twin_tub_washer` (`₱2,400`), `stick_vacuum` (`₱2,200`), `air_fryer` (`₱2,800`), `cozy_laptop` (`₱3,200`, unlocks Laptop hub), `dishwasher` (`₱4,800`), `smart_fridge` (`₱5,200`), `robo_walis` (`₱5,800`, auto-clean), `smart_washer_dryer` (`₱6,500`) | `lib/data/appliances_catalog.dart`, `lib/models/chore_models.dart`, `lib/state/game_controller.dart` |
| **14 *Pinggang Pinoy* Recipes** | Implemented | Go/Grow/Glow nutrition tags, quality tiers (`warm`, `delicious`, `masterpiece`), toddler serving, husband *baon* packing, and family dinners | `lib/data/recipes_catalog.dart`, `lib/models/recipe_models.dart`, `lib/screens/cooking_screen.dart` |
| **24 *Palengke* Groceries & Daily Deals** | Implemented | Produce (9), Protein & Seafood (8), Pantry Staples (6), Household (1) priced `₱25–₱240`, plus 3 rotating 25%-off daily deals | `lib/data/grocery_catalog.dart`, `lib/models/finance_models.dart`, `lib/screens/grocery_screen.dart` |
| **Mom's Laptop / Budget Notebook** | Implemented | Bills (`Electricity`, `Water`, `Wi-Fi`, `Rent`, `Toddler Supplies`) with auto-pay & on-time streak, transaction ledger, category chart, savings goal, pinned recipes grocery list | `lib/screens/laptop_screen.dart`, `lib/models/finance_models.dart` |
| **Cozy Smartphone & Relationships** | Implemented | Rotating incoming husband call scripts, 4 outgoing actions (incl. *pabili* delivery), chats with **Lola Ising**, **Ate Tess**, and **Tita Nene**, 4 date themes with cutscenes, Polaroid Family Memories | `lib/screens/phone_screen.dart`, `lib/models/phone_models.dart`, `lib/data/dialogue_catalog.dart` |
| **Toddler Care & Daily Loop** | Implemented | 4 cozy meters (tummy, nutrition, freshness, joy), play/bathe/nap actions, 6 milestones, Mom XP/levels, *Kape Break* zero-fail recovery, 3 daily quests, `DaySummaryDialog` | `lib/models/toddler_models.dart`, `lib/models/game_state.dart`, `lib/screens/chore_minigames.dart`, `lib/screens/day_summary_dialog.dart` |
| **Atomic Dual-Key Save & Audio** | Implemented | `tahanan_save_v1` + `tahanan_save_v1_backup` with self-healing backup recovery; original 8 synthesized F-major pentatonic WAVs wrapped defensively in `CozyAudioService` | `lib/state/save_repository.dart`, `lib/audio/cozy_audio_service.dart`, `assets/audio/*.wav` |
| **Onboarding, Settings & Artwork** | Implemented | Family naming, 4 Mom outfit swatches, BGM/SFX toggles & volume sliders, `nightWarmth` (`0.5–1.0`), generated `hero_banner.png`, `icon.png`, Android mipmaps | `lib/screens/title_screen.dart`, `lib/screens/settings_dialog.dart`, `lib/widgets/cozy_widgets.dart`, `assets/images/hero_banner.png`, `assets/images/icon.png` |

---

## `v2.0.0` — Living Tahanan, Night Lighting & Walkable Outings

| Feature | Status | Details | Primary Source Files |
| :--- | :---: | :--- | :--- |
| **Expressive '90s Filipino Chibis** | Implemented | Redesigned Maya, Milo, and Paolo with cozy *tsinelas*, hair sheen, animated limbs, speech bubbles, initial `CharacterPose` states, and 5 `ToddlerPose` states | `lib/rendering/character_painter.dart` |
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
| **MacBook / Desktop Split Companion** | Implemented | Responsive breakpoint `HomeScreen.desktopBreakpoint = 840.0`: live home + 7-tab dock on left, framed right panel with isolated nested `Navigator` using non-modal `_DockedPanelRoute` | `lib/screens/home_screen.dart`, `lib/widgets/cozy_focus_companion.dart` |
| **Zen Focus Pomodoro Mode** | Implemented | `CozyFocusTimerController` (`15 / 25 / 45` min presets, default `25`), full-bleed serene room view, floating `ZenFocusOverlayBar`, persistent `focusSessionsCompleted` counter (`Focus: X`), headphones HUD toggle (desktop & mobile) | `lib/widgets/cozy_focus_companion.dart`, `lib/screens/home_screen.dart`, `lib/models/game_state.dart` |
| **Real-Time Cozy Check-In Mode** | Implemented | `GamePacingMode` (`playableDays` vs `cozyCheckIn`), `lastActiveEpochMs` wall-clock sync, `AwaySummaryData`, `WelcomeBackDialog` (with accurate cross-midnight `energyBeforeAway` delta), `Live · Next` HUD skip chip, Settings `Daily Pace` picker | `lib/models/game_state.dart`, `lib/state/game_controller.dart`, `lib/widgets/cozy_focus_companion.dart`, `lib/screens/settings_dialog.dart`, `lib/screens/title_screen.dart` |
| **Wide Desktop Outings & Title Screen** | Implemented | 2-column desktop `TitleScreen`; wide `OutingWorldScreen` (`58%` walkable world + `400px` framed vendor picker & checkout card) | `lib/screens/title_screen.dart`, `lib/screens/outing_world_screen.dart` |
| **Desktop Responsive & Semantics Tests** | Implemented | Unit & widget tests verifying Pomodoro logic, split docking, Live Preview persistence, zero `BlockSemantics` regressions, wide outings, `WelcomeBackDialog`, and `360×780` mobile layout | `test/screens/desktop_responsive_test.dart` |

---

## `v4.0.0` — Watercolor Assets, Home Inventory & TikTok ASMR Restocking

| Feature | Status | Details | Primary Source Files |
| :--- | :---: | :--- | :--- |
| **Illustrated Item PNG Sprites (v4 Baseline)** | Upgraded in v5 | Shipped **58** AI-generated watercolor sprites + **18** matching pastel storybook groceries (`256×256` RGBA); all 18 upgraded to AI watercolor in `v5.0.0` | `assets/images/items/*.png`, `pubspec.yaml` |
| **12 TikTok Storage Containers** | Implemented | 3 zones (`StorageZone`: **Freezer** 3, **Fridge** 5, **Pantry** 4): 10 starter-unlocked + 2 unlockable (`freezer_flex_bin` `₱450`, `pantry_turntable` `₱550`), `neatnessScore` (`0..100`) | `lib/models/storage_models.dart`, `lib/models/models.dart`, `lib/models/game_state.dart` |
| **ASMR Restocking & Bonus Loop** | Implemented | Free placement anywhere (never blocked) + `"Perfect Chill!"` ideal-zone feedback, `moveStorageItem`, `removeStorageItem`, `buyStorageContainer`, `autoOrganizeStorage`, Restock Bonus (`+₱80`, `+25 XP`), `"ASMR Ref Restocked! 🧊"` memory | `lib/state/game_controller.dart`, `test/state/game_controller_test.dart` |
| **Owned Home Inventory Placement** | Implemented | `placedCountForItem`, `unplacedOwnedFurnitureIds`, `unplacedOwnedApplianceIds`, and `placeOwnedFurniture` supporting ownership checks and open-cell placement across unlocked rooms | `lib/state/game_controller.dart`, `test/state/game_controller_test.dart` |
| **Backward-Compatible v3 → v4 Migration** | Implemented | Saves missing the `storage` JSON key seamlessly initialize `HomeStorageState.initial()` | `lib/models/game_state.dart`, `test/state/game_controller_test.dart` |
| **Docs Suite & MacBook Emulator Script** | Implemented | Rewritten `README.md`, 5 structured `docs/*.md` guides, and idempotent macOS emulator launcher (`arm64-v8a` / `x86_64`) | `README.md`, `docs/*.md`, `scripts/setup_mac_android_emulator.sh` |
| **Live GitHub Pages Web Deployment** | Implemented | Public browser preview hosted at https://mark-ai-0420.github.io/tahanan-cozy-mom/ | GitHub Pages (`build/web`) |

---

## `v5.0.0` — Complete Watercolor Art, ASMR Audio, Weather, A* & Rebalanced Economy

| Feature | Status | Details | Primary Source Files |
| :--- | :---: | :--- | :--- |
| **76 / 76 AI Watercolor Storybook Sprites** | Implemented | Upgraded all 18 remaining groceries (`sheet_12_produce_b_protein`, `sheet_13_seafood_meat`, `sheet_14_pantry`, plus rounded baby-spinach override); **zero fallback sprites remain**. `76` PNGs (`5,327,862 B`), `256×256` RGBA, dual-backdrop QA (`#C89B6E` / `#FFF8EE`) | `assets/images/items/*.png` |
| **15 Offline WAVs & 4-Voice SFX Pool** | Implemented | Added 7 synthesized `22,050 Hz` mono 16-bit PCM WAVs (`ambient_rain`, `ambient_birds`, `ambient_crickets`, `fridge_pop`, `egg_roll`, `paper_stamp`, `wood_thud`, `650,788 B` new; `2,509,514 B` total). 4-voice SFX pool, `syncAmbient`, real `pause()`/`resume()`, `try/catch` haptics, first-gesture BGM retry | `assets/audio/*.wav`, `lib/audio/cozy_audio_service.dart`, `lib/app.dart` |
| **Cozy Weather (`sunny`, `breezy`, `rainy`)** | Implemented | `WeatherKind` enum, `GameSettings.ambientEnabled` & `weatherEnabled`, `cycleWeather()`, rain streaks, *capiz* droplets, balcony ripples, curtain sway, auto-watering balcony plants on rainy days | `lib/models/game_state.dart`, `lib/rendering/lighting_overlay.dart`, `lib/rendering/particle_system.dart`, `lib/screens/settings_dialog.dart` |
| **6×6 A* Pathfinding & 17 Character Poses** | Implemented | Obstacle-aware A* pathfinding around rotated furniture (no corner cutting, BFS fallback, soft separation); 7 new `CharacterPose` states (`washingDishes`, `tidyingToys`, `sippingKape`, `foldingLaundry`, `carryingMilo`, `huggingMilo`, `readingBook`); double-blinks, mood eyes/brows, watercolor sepia outlines (`alpha: 0.68`) | `lib/rendering/room_actor_controller.dart`, `lib/rendering/character_painter.dart` |
| **Pendant Canopy, Lighting & Post-`drawQueue` Bubbles** | Implemented | Brass canopy + breeze-swaying `pendant_glow_lamp` + synced floor light pool, Hermite/smoothstep ramps, room-scoped `saveLayer` clipping, `LampAnchor.color` tinting, grounded sun/lamp shadows, floor sunbeam, balcony sky parity, `porchBulb` anchor, edge-faded dust motes, Lissajous fireflies; post-`drawQueue` overlap-nudged bubbles & vector chore icons | `lib/rendering/isometric_room_painter.dart`, `lib/rendering/furniture_painter.dart`, `lib/rendering/lighting_overlay.dart`, `lib/rendering/room_viewport.dart`, `lib/rendering/item_sprite_registry.dart` |
| **Rebalanced Economy & Progression** | Implemented | Starter cash `₱2,200`, decoupled *alkansya* `savingsGoal` (`₱600 / ₱3,200`), `HouseTier` (`₱8,500 / Lv.3`, `₱16,500 / Lv.5`), appliance gates (`Lv.1, 2, 5, 6, 7`), furniture (`Lv.1–5`), recipes (`Lv.1–3`, `nutritionScore` `54–71`), 50% trade-ins (`-₱1,200` / `-₱1,100`), `totalCookingEnergyDiscount` cap `0.60`, `cookingSweetSpotBonus` (`0..0.14`), `onTimeBillStreak` cap `5` (`+₱500`), weekly Meralco/Rent (`₱2,480`) & biweekly Water/Toddler/Wi-Fi (`₱1,969`), `Playable Days` `~6 min/day at 1×` (`2.67` min/s, `1×/2×/3×`), `Kape` 3 full (`+35`/`+6`) + decaf (`+15`/`0`), warmth bonuses (`baon +₱50`, `dinner +₱65`, `waterPlant +₱25`), `eatDishAsMom` (`+25` energy/`+10 XP`) | `lib/models/game_state.dart`, `lib/models/finance_models.dart`, `lib/models/room_models.dart`, `lib/data/appliances_catalog.dart`, `lib/data/recipes_catalog.dart`, `lib/data/furniture_catalog.dart`, `lib/state/game_controller.dart` |
| **Daily Caps, Focus Gating & Storage Sync** | Implemented | Phone call caps (`request_budget` `1×/day`, *pabili* `2×/day`, `miss_you` `2×/day`), `80` message / `60` memory caps, `husbandAtWork` unified (`485..1014`), Focus `canClaim` (`>= 50%` elapsed) + `4/day` cap, `'bill'`/`'grocery'` daily quests, unified `storage ↔ pantry` FIFO deduct, `restockRewardEligible`, `tomato: 2` in crisper & `sayote: 1` in starter bag, `SaveRepository` `_saveChain` mutex & 4-key decode guard | `lib/models/phone_models.dart`, `lib/models/storage_models.dart`, `lib/data/dialogue_catalog.dart`, `lib/state/save_repository.dart`, `lib/state/game_controller.dart`, `lib/widgets/cozy_focus_companion.dart` |
| **ASMR Fridge Choreography** | Implemented | `isDocked`, 5-col 10-slot Rolling Egg Tray with staggered roll-forward, Acrylic Turntable spin, elastic bounce-settle, `~70ms` Auto-Sort cascade, always-enabled `Tidy Misplaced ✨`, `Place all ×N` bayong chips, zone particle bursts, `Glass Meal-Prep` dish count + freshness badges + `Feed`/`Baon`/`Dinner`/`Eat` | `lib/screens/fridge_restock_screen.dart` |
| **Dish-Aware Cooking & Distinct Chores** | Implemented | `isDocked`, `ItemArtwork` dishes, palayok waves / blender swirl / air-fryer glow, rotating ingredient arcs, golden lid-lift reveal, `Serve Family Dinner` / `Eat` / `Date Night` CTAs; `harvestHerbs` shears, 4th Kalamansi pot, *batya* → twin-tub → front-load progression, `dishwasher` halves spots (`4 → 2`), horizontal drag/swipe gestures | `lib/screens/cooking_screen.dart`, `lib/screens/chore_minigames.dart` |
| **Palengke & Outing Polish** | Implemented | `eggs` in `Suki Pantry Racks`, grounded exit arch vector house icon, tighter hitboxes, aisle deflection, left-pane-scoped toasts, `Buy Extra (×N)`, shared `_cart` with `GroceryScreen` (`On List` filter chip), parallax *banderitas*, distinct vendor outfits, ice glints, spinning jeepney wheels | `lib/screens/outing_world_screen.dart`, `lib/rendering/outing_world_painter.dart`, `lib/screens/grocery_screen.dart`, `lib/screens/travel_loading_screen.dart` |
| **Phone Polaroid Lightbox, TahananOS Splash & `"PAID"` Stamp** | Implemented | `isDocked` clean headers, Polaroid lightbox + camera flash, candlelight bokeh date cutscenes, double-book prevention; scrollable Paper Notebook + jump pills, one-time `_TahananOsBootSplash`, animated glass *alkansya* jar, `Safe to Spend` banner, Day 7/14 bill preview, `"PAID"` rubber stamp + `playPaperStamp()`; real `xpEarnedToday` in `DaySummaryDialog` (`5:00 PM` fix) | `lib/screens/phone_screen.dart`, `lib/screens/laptop_screen.dart`, `lib/screens/day_summary_dialog.dart`, `lib/screens/settings_dialog.dart` |
| **Clean `isDocked` Home, Decor & Title Polish** | Implemented | `isDocked: true` on all 7 right-pane docked screens, `CozyDeskCompanionPanel` shortcuts above the fold at `1280×800`, `Escape` shortcut, `320–420px` split clamp, `_CozyPressScale` buttons (`>= 40px`), `Walls` tab + `FurnitureCategory` chips + `50% Trade-In` pills + tiled surface swatches, `TitleScreen` sticky `Move Into Tahanan` bar + 2×2 outfit swatches + live avatar preview | `lib/screens/home_screen.dart`, `lib/screens/decor_shop_sheet.dart`, `lib/screens/title_screen.dart`, `lib/widgets/cozy_widgets.dart`, `lib/widgets/item_artwork.dart` |

---

## Test Suite Overview

| Test File | Focus |
| :--- | :--- |
| `test/state/game_controller_test.dart` | Simulation engine, clock/rollover, appliances, trade-ins, cooking, bills, phone/dates, caps, atomic queued save/backup recovery, cross-midnight check-in, storage & inventory |
| `test/rendering/isometric_math_test.dart` | Isometric projection round-trip, depth sorting, A* pathfinding, weather/lighting, pendant canopy, `RoomViewport` render |
| `test/screens/gameplay_screens_test.dart` | Home, cooking, chores, toddler care, decor shop live preview |
| `test/screens/life_apps_test.dart` | Laptop budget hub, *alkansya* jar, grocery planner, smartphone, settings pacing & weather |
| `test/screens/v4_features_test.dart` | Owned inventory placement, TikTok ASMR fridge restocking, `GroceryScreen` `ItemArtwork` & checkout restock |
| `test/screens/desktop_responsive_test.dart` | `CozyFocusTimerController`, desktop split view, semantics visibility, Zen View, `WelcomeBackDialog`, wide outings, mobile regression |
| `test/widget_test.dart` | App root boot & onboarding flow |
