# Game Design & Art Direction — Tahanan: Cozy Mom Life

This guide defines the product vision, research-backed design pillars, visual and audio direction, dual-platform UX architecture, and asset/versioning pipeline for **Tahanan: Cozy Mom Life**.

---

## 1. Product Vision

*Tahanan* (Tagalog for **"home"**) captures the quiet warmth of caring for a young Filipino family inside a sunlit pastel cutaway house. Rather than punishing timers, energy walls, or intrusive monetization, every session invites players to slow down: simmer *Chicken Tinola*, pack Paolo's *baon*, giggle with Milo over wooden blocks, browse *Palengke* stalls on foot, tuck fresh groceries into clear acrylic fridge bins, or keep Tahanan open beside their work laptop as a gentle Pomodoro desk companion.

---

## 2. Five Research-Backed Design Pillars

| # | Pillar | Why It Matters | How Tahanan Implements It |
| :-: | :--- | :--- | :--- |
| 1 | **Zero Forced Ads & Zero Fail States** | Cozy players abandon life-sims that interrupt calm loops with interstitial ads, paywalls, or punitive starvation/bankruptcy states. | Release APK omits `android.permission.INTERNET` entirely. Low energy is restored freely via *Kape Break* or rolling to a new day; toddler meters gently decay without ever triggering a "game over." |
| 2 | **Atomic Dual-Key Save** | Mobile OS kills and browser tab reloads can truncate single-key JSON saves and destroy days of cozy progress. | `SaveRepository` (`lib/state/save_repository.dart`) maintains `tahanan_save_v1` and `tahanan_save_v1_backup`. Every save promotes the last valid primary snapshot to backup first; corrupt or truncated JSON transparently self-heals from backup. All `fromJson` factories apply defensive defaults and clamping via `lib/models/json_helpers.dart`. |
| 3 | **Live Preview & Tap-Then-Place** | Decorating games feel frustrating when buyers commit currency blindly or fight finicky isometric drag hitboxes on small phones. | `DecorShopSheet` + `GameController.previewFurniture` / `previewSurface` project a shimmering live preview ghost directly onto the room before spending a single peso. Owned items live in inventory and support **tap-then-place**, rotate, and store actions on a clean `6×6` isometric grid. |
| 4 | **Warm Darkened Lamp-Lit Nights** | Either flat daylight 24/7 (no passage of time) or pitch-black nights (unreadable rooms) breaks cozy immersion. | `LightingOverlay` shifts smoothly from Capiz morning sun to golden sunset to a dreamy twilight indigo veil punched out by warm golden-amber lamp halos (`saveLayer` + `BlendMode.dstOut`). Players can even toggle individual lamps on/off (`GameState.lampOverrides`). |
| 5 | **Appliances Ease Chores Without Removing Fun** | In life-sims, chores should evolve from tactile hands-on moments into satisfying upgrades—never become permanent tedium or erase interactivity. | The 10 appliances in `AppliancesCatalog` grant real discounts and bonuses (`energyDiscount` capped at `0.70` for chores / `0.60` for cooking; `qualityBonus` up to `1.0`; `cookingSweetSpotBonus` up to `0.14`; 50% trade-in credits on `twin_tub_washer` → `smart_washer_dryer` `-₱1,200` and `stick_vacuum` → `robo_walis` `-₱1,100`). Even the **Robo-Walis Helper** gently auto-sweeps while keeping cooking, decorating, toddler care, and *Palengke* trips rewarding. |

---

## 3. Aesthetic & Art Direction Guide

### Visual Identity: Nostalgic '90s Filipino Pastel Watercolor / Gouache
- Hand-painted storybook charm grounded in familiar Filipino home details: *capiz* shell window light, woven *rattan/solihiya* furniture, *banig* weave mats, *palanggana* wash basins, *tsinelas* house slippers, potted *malunggay* and *kalamansi*, *tabo*/bubble bath moments, and *bayong* market baskets.
- Soft warm cocoa ink outlines (`#5A4035` via `CozyPalette.outlinePaint()`, softened to `alpha: 0.68` on characters) replace harsh pure-black strokes.
- High-key cream surfaces (`#FFF8EE`, `#FFFCF7`) keep cards crisp and readable on both bright daytime screens and dim lamp-lit evenings.
- Rounded storybook radii from `CozyPalette`: `radiusSmall = 10.0`, `radiusMedium = 16.0`, `radiusLarge = 22.0`, `radiusPill = 999.0`.

### Exact `CozyPalette` Hex Codes
Source of truth: [`lib/rendering/cozy_palette.dart`](../lib/rendering/cozy_palette.dart)

#### Core Shared Palette
| Token | Hex | ARGB | Primary Usage |
| :--- | :--- | :--- | :--- |
| `cream` | `#FFF8EE` | `0xFFFFF8EE` | App canvas & sunlit backdrop cream |
| `peach` | `#F6C6AD` | `0xFFF6C6AD` | Warm accent, fallback outfit tone, highlights |
| `terracotta` | `#D98A6C` | `0xFFD98A6C` | Primary warm buttons, roof/pottery accents |
| `sage` | `#8DB39B` | `0xFF8DB39B` | Nature accents, nutrition/Glow indicators, toggles |
| `sageLight` | `#DCECE1` | `0xFFDCECE1` | Soft sage pill & card backgrounds |
| `honeyWood` | `#D4A373` | `0xFFD4A373` | Rattan, desks, tables, floor wood trim |
| `cocoaInk` | `#5A4035` | `0xFF5A4035` | Primary ink, readable body text, storybook outlines |
| `warmAmber` | `#F7C66E` | `0xFFF7C66E` | Lamp halos, coins, golden afternoon accents |
| `blush` | `#F2C1C8` | `0xFFF2C1C8` | Soft rose highlights, nursery accents, affection |
| `skyBlue` | `#AAD2E6` | `0xFFAAD2E6` | Daytime window sky, laundry & water accents |
| `lavenderNight` | `#4A4369` | `0xFF4A4369` | Cozy evening/twilight UI tint (never muddy black) |
| `cardSurface` | `#FFFCF7` | `0xFFFFFCF7` | Crisp elevated panels, dialogs, bottom sheets |
| `softBorder` | `#EBDCCB` | `0xFFEBDCCB` | Delicate card borders & dividers |
| `mint` | `#A8D5BA` | `0xFFA8D5BA` | Fresh kitchen/fridge accents, success states |
| `goldStar` | `#F2BE42` | `0xFFF2BE42` | Stars, milestones, masterpiece quality badges |
| `errorSoft` | `#E38E8E` | `0xFFE38E8E` | Gentle warning states (soft coral, never alarm red) |

#### Storybook Illustration Depth Tokens
| Token | Hex | ARGB | Primary Usage |
| :--- | :--- | :--- | :--- |
| `creamWarm` | `#FBF0DF` | `0xFFFBF0DF` | Subtle cream surface shading |
| `shadowSoft` | `#5A4035` @ 15.7% | `0x285A4035` | Ground contact ovals beneath characters & furniture |
| `wallTrim` | `#ECD6BB` | `0xFFECD6BB` | Baseboards & room trim |
| `windowFrame` | `#9E6E47` | `0xFF9E6E47` | Capiz window mullions & wooden casing |
| `capizGlow` | `#FFF2D1` | `0xFFFFF2D1` | Morning shell-diffused sunlight |
| `leafGreen` | `#77AC7A` | `0xFF77AC7A` | Plant mid-tone foliage |
| `leafDark` | `#52805A` | `0xFF52805A` | Foliage shadow accents |
| `butterYellow` | `#FCE9B8` | `0xFFFCE9B8` | Soft highlight cards, breakfast warmth |
| `roseHeart` | `#EB8A95` | `0xFFEB8A95` | Love meter, hearts, date nights |
| `dustyBlue` | `#8EB4C8` | `0xFF8EB4C8` | Cool secondary accent, appliance details |
| `slateText` | `#7B6357` | `0xFF7B6357` | Secondary captions & subtitles |

#### Starter Outfit Swatches (`lib/screens/title_screen.dart`)
- **Blush Rose**: `#E8A5A5`
- **Sage Leaf**: `#A8C3A0`
- **Peach Glow**: `#F2B89B`
- **Sky Linen**: `#A9C6DC`

### Capiz Morning Sun, Weather & `saveLayer` / `dstOut` Night Lamp Lighting Rules
Source of truth: [`lib/rendering/lighting_overlay.dart`](../lib/rendering/lighting_overlay.dart) and [`lib/rendering/particle_system.dart`](../lib/rendering/particle_system.dart)

1. **Sky Progression (`windowSkyColors`) & Balcony Parity**:
   - Hermite/smoothstep lighting ramps transition smoothly through Night (`#4A4E79` → `#7B6F9C`), Sunrise (`5:30–7:30 AM`), Day (`7:30 AM–4:00 PM`, continuous `7:00 AM` backdrop), and Golden Mango Sunset (`4:00–7:00 PM`).
   - Full balcony sky parity renders `dstOut` crescent moon, sun, multi-puff clouds, and twinkling stars.
2. **Weather States (`WeatherKind`: `sunny`, `breezy`, `rainy`)**:
   - Toggleable via `GameSettings.weatherEnabled` and `GameController.cycleWeather()`.
   - `breezy` and `rainy` amplify window curtain sway and ceiling pendant pendulum motion; `rainy` adds angled rain streaks, *capiz* window droplets, balcony ripples, edge-faded dust motes, and automatic balcony plant watering.
3. **Interior Ambient Wash, Pendant Canopy & Night Darkness**:
   - Room-scoped `saveLayer` clipping isolates twilight indigo-plum veils (`max alpha 0.58`) with grounded sun/lamp-aware shadows and a sweeping floor sunbeam.
   - Every **lit** `LampAnchor` (including `porchBulb` at night) punches a breathing radial cutout (`BlendMode.dstOut`) tinted by `LampAnchor.color` and scaled by `GameSettings.nightWarmth` (`0.50`–`1.00`, default `0.85`); lamps toggled **OFF** leave corners authentically dark.
   - A dedicated ceiling overlay pass draws `pendant_glow_lamp` with a brass canopy, dynamic cord, breeze sway, and synced floor light pool.
   - Ambient particles add edge-faded sunlit dust motes and evening Lissajous fireflies.

### Expressive Filipino Chibi, 6×6 A* Pathfinding & Bubble Rules
Source of truth: [`lib/rendering/character_painter.dart`](../lib/rendering/character_painter.dart) and [`lib/rendering/room_actor_controller.dart`](../lib/rendering/room_actor_controller.dart)

- **Warm Filipino Skin & Watercolor Shading**: Maya `#F4CEB2`, Milo `#F8DAC3`, Paolo `#ECC1A0`; dark espresso hair `#473028` / `#5D4135` with warm sheen `#835E4C`; softened cocoa-sepia outlines (`alpha: 0.68`) with radial head, blush, and outfit shading.
- **17 `CharacterPose` & 5 `ToddlerPose` States**: Added `washingDishes`, `tidyingToys`, `sippingKape`, `foldingLaundry`, `carryingMilo`, `huggingMilo`, and `readingBook` in `v5.0.0`, with non-periodic double-blinks, mood eyes/brows (sleepy `< 25` energy, sparkle eyes after chores/*kape*), Milo tap waves & breathing `Zzz` notes, and Paolo's work-outfit commute (`husbandAtWork` unified across `485..1014`).
- **6×6 A* Pathfinding**: Routes Maya, Milo, and Paolo around rotated furniture and appliance footprints (no corner cutting, BFS nearest-open fallback, soft actor separation) while allowing flat rugs/play mats, wall items, and ceiling pendants.
- **Post-`drawQueue` Speech Bubbles & Vector Chores**: All speech bubbles render in a post-`drawQueue` overlay pass with vertical overlap nudging, viewport clamping, `zenMode` fade (`0.28`), and grapheme-safe truncation (`String.characters`). Chore bubbles use crisp vector icons instead of tofu-prone emojis.

### Offline Synthesized Audio Design (15 WAV Clips)
Source of truth: [`lib/audio/cozy_audio_service.dart`](../lib/audio/cozy_audio_service.dart) and `assets/audio/*.wav`

- **15 bundled mono 16-bit PCM WAVs (`2,509,514 B` total)** — zero network calls, zero clipping:
  - **Original 8 (`44,100 Hz`)**: F-major pentatonic Rhodes electric piano & wooden marimba tracks (`bgm_lofi.wav`, `tap.wav`, `cook_simmer.wav`, `success_chime.wav`, `coin.wav`, `phone_ring.wav`, `heart.wav`, `level_up.wav`).
  - **7 New v5.0.0 ASMR & Ambient Clips (`22,050 Hz`, `650,788 B`)**: seamless circular-filtered ambient loops + crisp household foley:

| File | Rate | Size | Duration | Musical / Foley Role |
| :--- | :---: | :---: | :---: | :--- |
| `bgm_lofi.wav` | 44.1 kHz | 1.35 MB | 16.00 s | Seamless Rhodes/marimba chord loop |
| `tap.wav` | 44.1 kHz | 12.1 KB | 0.14 s | Soft wooden UI tap (`0.72` gain) |
| `cook_simmer.wav` | 44.1 kHz | 73.3 KB | 0.85 s | Gentle pot bubble & shimmer (`0.85` gain) |
| `success_chime.wav` | 44.1 kHz | 73.3 KB | 0.85 s | Warm ascending major triad chime (`0.90` gain) |
| `coin.wav` | 44.1 kHz | 36.2 KB | 0.42 s | Bright soft bell ding (`0.85` gain) |
| `phone_ring.wav` | 44.1 kHz | 77.6 KB | 0.90 s | Cozy pastel two-note ringtone (`0.88` gain) |
| `heart.wav` | 44.1 kHz | 48.3 KB | 0.56 s | Ascending two-tone love/joy sparkle (`0.82` gain) |
| `level_up.wav` | 44.1 kHz | 116.3 KB | 1.35 s | Uplifting pentatonic arpeggio (`0.95` gain) |
| `ambient_rain.wav` | 22.05 kHz | 215.4 KB | 5.00 s | Seamless cozy tropical rain loop (`syncAmbient`) |
| `ambient_birds.wav` | 22.05 kHz | 193.8 KB | 4.50 s | Seamless sunlit morning birds loop (`daylightFactor >= 0.35`) |
| `ambient_crickets.wav` | 22.05 kHz | 193.8 KB | 4.50 s | Seamless twilight/night crickets loop |
| `fridge_pop.wav` | 22.05 kHz | 6.9 KB | 0.16 s | Tactile fridge seal pop (`0.78` gain) |
| `egg_roll.wav` | 22.05 kHz | 10.4 KB | 0.24 s | Soft egg tray roll-forward cue (`0.75` gain) |
| `paper_stamp.wav` | 22.05 kHz | 8.7 KB | 0.20 s | `"PAID"` rubber stamp thump (`0.84` gain) |
| `wood_thud.wav` | 22.05 kHz | 6.5 KB | 0.15 s | Wooden furniture placement/rotate tick (`0.80` gain) |

- **4-Voice SFX Pool & Resilience**: Overlapping taps/rolls/stamps never clip each other. A dedicated ambient loop player auto-switches between rain, birds, and crickets via `syncAmbient(weather, daylightFactor, enabled)`. Real `pause()`/`resume()`, `try/catch` haptics, and a `Listener` first-gesture BGM retry in [`lib/app.dart`](../lib/app.dart) keep Web & headless tests crash-free.

---

## 4. Dual-Platform UX Architecture

Breakpoint source of truth: `HomeScreen.desktopBreakpoint = 840.0` ([`lib/screens/home_screen.dart`](../lib/screens/home_screen.dart))

| Dimension | Android Phone Portrait (`< 840px`) | MacBook / Wide Browser (`>= 840px`) |
| :--- | :--- | :--- |
| **Root Composition** | Full-width isometric room viewport + compact top HUD + room tabs + bottom **6-tab** dock | Side-by-side `Row`: left pane (HUD, Room Switcher, `RoomViewport`, **7-tab** dock) + framed right card (`clamp(320, 420)px`) |
| **Docked Sub-Apps** | Modal bottom sheets / peekable Phone & Laptop drawers | Nested `Navigator` using non-modal `_DockedPanelRoute extends OverlayRoute<void>`; all 7 docked screens accept `isDocked: true` to remove duplicate close buttons & drag handles (`Escape` closes active overlay) |
| **Live Desk Companion** | Accessible via Zen Mode toggle | Always visible on the default right pane (`CozyDeskCompanionPanel`): Pomodoro timer (`15 / 25 / 45` min presets, `canClaim` ≥ 50% elapsed, `4/day` cap), steam mug animation, Family At-a-Glance, 3 Daily Quests, and above-the-fold Quick Shortcuts at `1280×800` |
| **Zen Focus Mode** | Available on mobile via headphones HUD button | Full-bleed serene `RoomViewport` (`zenMode: true` fades bubbles & chore tokens) + compact top-left pill + floating `ZenFocusOverlayBar` (`15/25/45m` presets, `Start`/`Pause`, `Reset`, gated `Claim`, `Exit Zen`) |
| **Walkable Outings** | Vertical 50/50 split (`OutingWorldScreen`) | Wide `58%` walkable isometric world + `400px` framed right stall picker & checkout card; left-pane-scoped toasts never cover `Buy` buttons |
| **Pacing Modes** | `Playable Days` (`~6 min/day at 1×`, `2.67` min/s, `1× / 2× / 3×` speed cycle, pause anytime) or `Cozy Check-In` (real-clock sync + `Live`/`Freeze` + `Sync Now` + *Welcome Back* dialog) | Identical across platforms |

---

## 5. Versioning & Asset Pipeline

### Illustrated Item Sprite Pipeline (`assets/images/items/`)
1. **76 / 76 AI-Generated Pastel Watercolor Storybook Sprites**: All 14 sprite sheets (11 sheets from `v4.0.0` + 3 upgraded grocery sheets `sheet_12_produce_b_protein`, `sheet_13_seafood_meat`, `sheet_14_pantry` + rounded baby-spinach override in `v5.0.0`) are generated via `generate_image` on flat `#FFFFFF` backgrounds with warm `#4A3728` ink and pastel watercolor shading—**zero fallback sprites remain**.
2. **Row-Major Naming Contract**: Each asset maps directly to its exact catalog/storage ID (`<id>.png`), totaling **76 / 76 illustrated PNG sprites** (`5,327,862 B`):
   - **36** furniture items matching `FurnitureCatalog.all`
   - **10** appliances matching `AppliancesCatalog.all`
   - **24** groceries matching `GroceryCatalog.all` (**all 24 AI watercolor**)
   - **6** storage organizer illustrations (`container_egg_tray`, `container_crisper_bin`, `container_freezer_tub`, `container_milk_caddy`, `container_glass_jar`, `container_tupperware`)
3. **Slicing, Cutout Cleanup & Dual-Backdrop QA**: Corner-seeded BFS flood-fill removes exterior white while preserving interior whites (eggs, milk bottles, cloud lamp, white fridges), clearing trapped gaps (e.g., `shrimp` legs/antennae, `detergent` handle cutout), outputting `256×256` RGBA PNGs with transparent corners and dual-backdrop inspection on `#C89B6E` honey wood and `#FFF8EE` warm cream.
4. **Batched Runtime Preloading**: `ItemSpriteRegistry` loads sprites in parallel batches (`batchSize = 10`) while `ItemArtwork` uses `gaplessPlayback: true`, capped `cacheWidth`/`cacheHeight`, and pastel shimmer crossfades.
5. **Flutter Asset Declaration**: Listed under `flutter.assets` in `pubspec.yaml` (`assets/audio/`, `assets/images/`, `assets/images/items/`).

### Versioning Convention
- Feature generations are documented semantically as **`v1.0.0`**, **`v2.0.0`**, **`v3.0.0`**, **`v4.0.0`**, **`v5.0.0`** in [`docs/CHANGELOG.md`](CHANGELOG.md) and [`docs/FEATURES_IMPLEMENTED.md`](FEATURES_IMPLEMENTED.md):
  - **Major (`X.0.0`)**: New gameplay pillars, visual overhauls, asset completions, or platform modes.
  - **Minor (`5.X.0`)**: Polish packs, new recipes/furniture/events, UX enhancements.
  - **Patch (`5.0.X`)**: Bug fixes, balance tweaks, asset re-slices.
- **Note on `pubspec.yaml`**: `pubspec.yaml` currently holds `version: 1.0.0+1` (propagated to Android `versionName` / `versionCode`). Future Play Store and tagged releases should bump `version: <major>.<minor>.<patch>+<buildNumber>` alongside updating `docs/CHANGELOG.md` and `docs/FEATURES_IMPLEMENTED.md`.
