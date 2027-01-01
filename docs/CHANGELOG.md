# Changelog — Tahanan: Cozy Mom Life

All notable feature generations and changes for **Tahanan: Cozy Mom Life** are documented here following [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

> **Build Metadata Note**: `pubspec.yaml` currently carries `version: 1.0.0+1` (Android `versionName: 1.0.0`, `versionCode: 1`). Milestone versions below (`v1.0.0`–`v5.0.0`) track the major feature generations shipped in this repository.

---

## [v5.0.0] — 2026-12-31

### Added
- **76 / 76 AI-Generated Watercolor Storybook Sprites (`assets/images/items/`)**: Upgraded the remaining 18 grocery items (`sheet_12_produce_b_protein`, `sheet_13_seafood_meat`, `sheet_14_pantry`, plus a rounded baby-spinach override replacing the kangkong-like pose) to pastel watercolor storybook artwork matching sheets 01–11—**zero fallback sprites remain**. All `76` PNGs (`5,327,862 B` total) are `256×256` RGBA with cleared handle/shrimp gaps and dual-backdrop QA on `#C89B6E` honey wood and `#FFF8EE` warm cream.
- **7 New Offline ASMR & Ambient WAV Clips (`assets/audio/`)**: Added `ambient_rain.wav` (`5.00s`), `ambient_birds.wav` (`4.50s`), `ambient_crickets.wav` (`4.50s`), `fridge_pop.wav` (`0.16s`), `egg_roll.wav` (`0.24s`), `paper_stamp.wav` (`0.20s`), and `wood_thud.wav` (`0.15s`) at `22,050 Hz` mono 16-bit PCM (`650,788 B` new audio; **15 WAVs**, `2,509,514 B` total).
- **4-Voice SFX Pool & Dynamic Ambient Channel (`lib/audio/cozy_audio_service.dart`)**: Upgraded `CozyAudioService` with a 4-voice SFX pool, `isBgmPlaying`, `playFridgePop()`, `playEggRoll()`, `playPaperStamp()`, `playWoodThud()`, weather/time-matched `syncAmbient(weather, daylightFactor, enabled)`, real `pause()`/`resume()`, `try/catch` haptics, and first-gesture BGM retry in `lib/app.dart`.
- **Cozy Weather System (`WeatherKind`)**: Added `sunny`, `breezy`, and `rainy` weather states (`GameSettings.ambientEnabled`, `GameSettings.weatherEnabled`, `GameController.cycleWeather()`), rain streaks, *capiz* window droplets, balcony ripples, stronger breezy/rainy curtain sway, and automatic balcony plant watering on rainy days.
- **6×6 A* Pathfinding & Expanded Character Routines**: Added obstacle-aware 6×6 A* pathfinding (no corner cutting, BFS nearest-open fallback, soft actor separation) in `RoomActorController`, plus 7 new `CharacterPose` states (`washingDishes`, `tidyingToys`, `sippingKape`, `foldingLaundry`, `carryingMilo`, `huggingMilo`, `readingBook` — 17 total), non-periodic double-blinks, mood eyes/brows, and softened cocoa-sepia watercolor outlines (`alpha: 0.68`).
- **Ceiling Pendant Canopy & Enhanced Lighting**: Added a dedicated ceiling overlay pass for `pendant_glow_lamp` (brass canopy, dynamic cord, breeze pendulum sway, synced floor light pool), Hermite/smoothstep lighting ramps, room-scoped `saveLayer` clipping, `LampAnchor.color` tinting, grounded sun/lamp-aware shadows, sweeping floor sunbeam, balcony sky parity (`dstOut` crescent moon, sun, clouds, stars), `porchBulb` night anchor, edge-faded dust motes, and Lissajous fireflies.
- **Post-`drawQueue` Speech Bubbles & Vector Chore Icons**: Moved speech bubbles into a post-`drawQueue` overlay pass with vertical overlap nudging, viewport clamping, `zenMode` fade (`0.28`), and grapheme-safe truncation; replaced all 6 chore bubble emojis with crisp vector icons (zero tofu glyphs).
- **Decoupled *Alkansya* Jar, Trade-Ins & Safe-to-Spend**: Added `depositToSavingsGoal` / `withdrawFromSavingsGoal` wired to an animated glass *alkansya* jar, `unpaidDueSoonTotal` / `safeToSpendCash` banner & header pill, 50% appliance trade-in rebates (`smart_washer_dryer` `-₱1,200` with `twin_tub_washer`, `robo_walis` `-₱1,100` with `stick_vacuum`), and `moveFurnitureToRoom` / `eatDishAsMom` (`+25` energy, `+10 XP`).
- **One-Time TahananOS Boot Splash & `"PAID"` Rubber Stamp**: Added `_TahananOsBootSplash` on first `hasLaptop` `false → true` transition, sage-green `"PAID"` rubber-stamp thump with `playPaperStamp()`, Day 7/14 recurring bill preview (`₱2,480` / `₱1,969`), and scrollable ruled Paper Notebook with quick jump pills.
- **Phone Polaroid Lightbox & Date Polish**: Added tap-to-view Polaroid lightbox with tilt-lift animation, dashed empty-state outlines, white camera-shutter flash, candle bokeh + typewriter fade-in date cutscenes, double-book prevention, and `Ready Today! (+5 Love)` vs. `Celebrate Early`.
- **Distinct Chore Minigames & Dish-Aware Cooking**: Added `harvestHerbs` shears prompt, 4th Kalamansi pot, *batya*/washboard → twin-tub → front-load drum progression, `dishwasher` halving `washDishes` spots (`4 → 2`), horizontal drag/swipe on sweeping & *batya* wash, dish-aware prep (palayok waves, blender swirl, air-fryer glow), golden lid-lift Serve reveal, `Serve Family Dinner`, `Eat`, and `Serve for Date Night` CTAs.
- **TikTok ASMR Fridge Choreography**: Added responsive 5-col 10-slot Rolling Egg Tray with staggered egg roll-forward, Acrylic Turntable spin, elastic bounce-settle, `~70ms` staggered Auto-Sort cascade, always-enabled `Tidy Misplaced ✨` mode, `Place all ×N` bayong chips, zone particle bursts, freshness badges (`Fresh today` / `Day N`), and quick `Feed` / `Baon` / `Dinner` / `Eat` actions on `Glass Meal-Prep`.
- **Clean `isDocked` Headers, Press Polish & Shortcuts**: Passed `isDocked: true` across all 7 right-pane docked screens (removing duplicate close buttons & drag handles), tightened `CozyDeskCompanionPanel` so `Quick Shortcuts` fit above the fold at `1280×800`, added `Escape` shortcut, `320–420px` desktop split clamp, `_CozyPressScale` tactile buttons (`>= 40px` hit targets), `CozyProgressBar` pearlescent sweep, `TitleScreen` sticky `Move Into Tahanan` bar + 2×2 outfit swatches + live avatar preview, and `ItemSpriteRegistry` parallel batch loader (`batchSize = 10`).

### Changed
- **Rebalanced Economy & Progression**:
  - Starter cash `₱2,200` with decoupled *alkansya* `savingsGoal.currentSaved: ₱600` (target `₱3,200`); `HouseTier` upgrades raised to `₱8,500 / Lv.3` (*Tahanang Maaliwalas*) and `₱16,500 / Lv.5` (*Pangarap na Tahanan*).
  - Catalog unlock gates enforced across `AppliancesCatalog` (`Lv.1, 2, 5, 6, 7`), `FurnitureCatalog` (`Lv.1–5`), `RecipesCatalog` (`Lv.1–3`), and `HouseTier` (`Lv.1, 3, 5`); `totalCookingEnergyDiscount` cap raised to `0.60` plus `cookingSweetSpotBonus` (`0..0.14`); all 14 recipe `nutritionScore` values rescaled `54–71`.
  - `onTimeBillStreak` capped at `5` (`+₱500` payday bonus, resets on overdue); weekly Meralco (`₱880`) + Rent (`₱1,600`) on `Day % 7 == 0` and biweekly Water (`₱320`) + Toddler (`₱650`) + Wi-Fi (`₱999`) on `Day % 14 == 0` without duplicating unpaid bills.
  - Daily call caps: `request_budget` `1×/day` (`+₱350`), `ask_grocery` (*pabili*) `2×/day`, `miss_you` `2×/day`; message (`80`) and memory (`60`) history caps; `husbandAtWork` unified with `husbandActivity` (`485..1014`).
  - Focus Pomodoro capped at `4/day` (`maxFocusClaimsPerDay = 4`) with `canClaim` gated at `>= 50%` elapsed; `End Early`/`Reset` separated from `Finish & Claim ☕`.
  - `Playable Days` pace standardized to `2.67` min/s (`~6 min/day at 1×`, `1× / 2× / 3×` speed cycle); `Kape Break` grants 3 full cups (`+35` energy / `+6` joy) then light decaf (`+15` energy / `0` joy).
  - Warmth bonuses added: `packBaonForHusband` `+₱50`, `serveFamilyDinner` `+₱65`, `waterPlant` `+₱25` (`6` energy).
  - Starter storage synced directly to `pantry` (`tomato: 2` in `ref_fruit_crisper`, `sayote: 1` added to starter bayong) with `neatnessScore` base `50`, `-6` misplaced, `+10` paid bin, and `restockRewardEligible` bonus gating.
  - `DecorShopSheet` tab shortened from `"Walls & Floors"` to `"Walls"`, owned furniture buys relabeled `Buy Extra (×N)`, and `Palengke` moved `eggs` to `Suki Pantry Racks` with tighter hitboxes, aisle waypoint deflection, parallax *banderitas*, and left-pane-scoped toasts.
  - `SaveRepository` gained a `_saveChain` Future queue mutex, optional `clock`, and 4-key decode validation; `DaySummaryData` tracks real `xpEarnedToday` and fixes `"6:30 PM"` → `"5:00 PM"` across summary & settings dialogs.

### Fixed
- **Duplicate Docked Close (`×`) Buttons**: Eliminated stacked inner/outer close chrome across all 7 right-pane docked panels on desktop (`>= 840px`).
- **Desktop Companion Above-the-Fold Layout**: Tightened vertical spacing so `Quick Shortcuts` fit without scrolling at `1280×800`.
- **Save & Render Integrity**: Guarded `readDouble` against `NaN`/`Infinity`, skipped unknown room keys on decode, added complete `shouldRepaint` predicates across room, chore, and travel painters, removed `build()` side effects in `PhoneScreen`, grounded the *Palengke* exit arch with a vector house icon (no tofu glyph), and fixed `Glass Meal-Prep` dish counts.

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
