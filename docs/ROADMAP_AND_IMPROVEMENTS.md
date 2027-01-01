# Roadmap & Improvements — Tahanan: Cozy Mom Life

This backlog captures prioritized improvements grouped by milestone so future updates stay focused, cozy, and high-impact.

> **Completed in `v5.0.0` (moved to [CHANGELOG.md](CHANGELOG.md) & [FEATURES_IMPLEMENTED.md](FEATURES_IMPLEMENTED.md)):**
> - **76 / 76 AI watercolor upgrade** for grocery sheets 12–14 (+ rounded baby spinach) — zero fallback sprites remain.
> - **7 new ASMR & ambient WAV clips** (`ambient_rain`, `ambient_birds`, `ambient_crickets`, `fridge_pop`, `egg_roll`, `paper_stamp`, `wood_thud`) + 4-voice SFX pool & ambient loop channel.
> - **Duplicate docked close (`×`) removal** via `isDocked: true` across all 7 right-pane docked screens.
> - **Desktop Companion above-the-fold `Quick Shortcuts`** at `1280×800`.
> - **Weather & Cozy Rain Mode** (`sunny`, `breezy`, `rainy`, capiz droplets, balcony ripples, rain ambience, auto-watered balcony plants).

---

## Priority Legend
- **P1**: Quick UX polish or high-visibility quality-of-life win
- **P2**: Engaging content expansion building on existing systems
- **P3**: Major seasonal, social, or multi-device architecture milestone

---

## `v5.1` — Tactile Feel & Release Metadata

Focus: act on post-v5.0 MacBook & Android tester feedback and align release packaging metadata.

| Priority | Item | Details / Target Files |
| :-: | :--- | :--- |
| P1 | **Drag-and-Drop Fridge & Pantry Restocking** | Complement tap-to-stock, `Place all ×N`, and staggered Auto-Sort with smooth `Draggable` / `DragTarget` gestures so players can physically drag eggs into the rolling egg dispenser or produce into crisper bins with spring snap feedback. (`lib/screens/fridge_restock_screen.dart`) |
| P1 | **Release Version Sync** | Align `pubspec.yaml` `version:` (`1.0.0+1` → `5.1.0+2`) so Android `versionName` / `versionCode` and GitHub Releases match milestone docs. |
| P2 | **Expanded Storage Quick Search & Filter** | Build on `DecorShopSheet`'s `FurnitureCategory` chips and `GroceryScreen`'s `On List` filter by adding lightweight chips (*All*, *Unplaced*, *Lamps*, *Plants*) and quick search inside fridge/pantry storage. |

---

## `v5.2` — Deeper Warmth & Visual Storytelling

Focus: reward repeat check-ins with charming visual progression and more personalization.

| Priority | Item | Details |
| :-: | :--- | :--- |
| P2 | **Illustrated Recipe Photo Cards** | Generate pastel watercolor dish cards (`assets/images/recipes/*.png`) for all 14 *Pinggang Pinoy* recipes, displayed in the cookbook, kitchen stage completion card, and Polaroid meal memories. |
| P2 | **Plant Growth Stages** | Track watering streaks for `monstera_pot`, `malunggay_pot`, `kalamansi_pot`, and `balcony_herb_garden` (Sprout → Leafy → Blooming/Fruiting) with harvestable bonus herbs & kalamansi. |
| P2 | **Expanded Filipino Outfits & Hairstyles** | Add more Mom *daster*/cardigan swatches (*Sampaguita White*, *Ube Cream*, *Mango Sorbet*, *Terracotta Floral*), headband/ponytail styles, and cozy outfit options for Milo and Paolo. |
| P2 | **More Wallpapers, Floorings & Wall Decor** | Add *Solihiya* cane accent walls, *Vigan* heritage tile flooring, *capiz* wall clocks, framed family photos, and woven wall fans (*abaniko*). |

---

## `v5.3` — Seasonal Filipino Events & Growing Family

Focus: celebrate beloved Filipino family traditions and give long-term saves heartfelt milestones.

| Priority | Item | Details |
| :-: | :--- | :--- |
| P3 | ***Simbang Gabi* & *Pasko* Parol Lights** | Optional seasonal toggle/calendar featuring glowing star-shaped *parol* window lanterns wired into `LightingOverlay`'s `dstOut` cutouts, gentle fairy-light chimes, and twilight evening strolls. |
| P3 | ***Noche Buena* & *Pasko* Recipes** | Limited-time cozy dishes (*Bibingka*, *Puto Bumbong*, *Creamy Fruit Salad*, *Chicken Sopas*, *Tablea Tsokolate*) with special family cutscene memories. |
| P3 | **Barangay *Fiesta* Events** | Pastel *banderitas* bunting across the balcony and *Palengke*, bonus market deals, celebratory *Pancit* & *Leche Flan* requests, and friendly visits from **Lola Ising**, **Ate Tess**, and **Tita Nene**. |
| P3 | **Toddler Growing Stages** | Gentle progression milestones for Milo (Baby → Curious Toddler → Preschooler) introducing new phrases, drawings pinned to the fridge, toy interactions, and *baon* school-prep quests. |
| P3 | **Neighbor House Visits** | Take a short stroll from the *Palengke* path to visit **Ate Tess's** garden patio or **Lola Ising's** heritage kitchen for gift exchanges and recipe tips. |

---

## `v6.0` — Optional Cloud Sync & Google Play Release

Focus: keep 100% offline play as the default while offering convenience for multi-device players and public store publishing.

| Priority | Item | Details |
| :-: | :--- | :--- |
| P3 | **Optional Firebase Auth + Firestore Cloud Sync** | Opt-in sign-in allowing seamless save sync between **MacBook/Web** and **Android phone** while keeping local dual-key `SharedPreferences` fully functional offline. Conflict resolution should prefer higher `day` / newer `lastActiveEpochMs` with a manual backup prompt. |
| P3 | **Privacy-First Local Export / Import** | JSON backup file export/import before (or alongside) cloud sync so players always own their family save. |
| P3 | **Android Play Store Signing & AAB Checklist** | Transition `android/app/build.gradle.kts` from debug release signing to a secure upload keystore (`key.properties`, kept out of git), enable R8/ProGuard verification, configure adaptive launcher icon layers (`mipmap-anydpi-v26`), generate signed `.aab` (`flutter build appbundle --release`), complete Play Console Data Safety ("Zero ads, optional sync only"), store screenshots (phone + tablet), and internal testing track rollout. |
| P3 | **Desktop Packaging Exploration** | Evaluate native macOS wrapper or PWA install manifest polish (`web/manifest.json`) for one-click dock launching beside work windows. |
