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
| 5 | **Appliances Ease Chores Without Removing Fun** | In life-sims, chores should evolve from tactile hands-on moments into satisfying upgrades—never become permanent tedium or erase interactivity. | The 10 appliances in `AppliancesCatalog` grant real discounts and bonuses (`energyDiscount` capped at `0.70` for chores / `0.55` for cooking; `qualityBonus` up to `1.0`). Even the **Robo-Walis Helper** gently auto-sweeps over time while keeping cooking, decorating, toddler care, and *Palengke* trips rewarding. |

---

## 3. Aesthetic & Art Direction Guide

### Visual Identity: Nostalgic '90s Filipino Pastel Watercolor / Gouache
- Hand-painted storybook charm grounded in familiar Filipino home details: *capiz* shell window light, woven *rattan/solihiya* furniture, *banig* weave mats, *palanggana* wash basins, *tsinelas* house slippers, potted *malunggay* and *kalamansi*, *tabo*/bubble bath moments, and *bayong* market baskets.
- Soft warm cocoa ink outlines (`#5A4035` via `CozyPalette.outlinePaint()`) replace harsh pure-black strokes.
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

### Capiz Morning Sun & `saveLayer` / `dstOut` Night Lamp Lighting Rules
Source of truth: [`lib/rendering/lighting_overlay.dart`](../lib/rendering/lighting_overlay.dart)

1. **Sky Progression (`windowSkyColors`)**:
   - Night (`< 5:30 AM` / `>= 9:00 PM`): pastel lavender-indigo (`#4A4E79` → `#7B6F9C`), never flat black.
   - Sunrise (`5:30 AM – 7:30 AM`): peach-butter transition (`#EAAC9E` → `#FDE3BA`).
   - Morning & Afternoon (`7:30 AM – 4:00 PM`): airy sky blue (`#91C9EA` → `#EAF7FC`).
   - Golden Mango Sunset (`4:00 PM – 7:00 PM`): soft rose-gold dusk (`#D69CB2` → `#F9C88E`).
2. **Interior Ambient Wash & Darkness**:
   - Morning Sun (`6:00 AM – 10:30 AM`): subtle warm golden `BlendMode.multiply` kiss (`#FFE4A8`, up to `10%` alpha).
   - Golden Hour (`4:00 PM – 5:30 PM`): warm honey wash (`#FFBE7B`, up to `22%` alpha).
   - Night Window (`< 6:00 AM` or `>= 5:30 PM`): when `eveningBlend > 0.12`, paints a deepened twilight indigo-plum veil (`#1F1E3E` blended toward `#282346`, max alpha `0.58`) inside a `canvas.saveLayer(rect, Paint())`.
3. **Lamp Cutouts (`BlendMode.dstOut`)**:
   - Every **lit** `LampAnchor` punches a soft, breathing (`±4%` sine pulse at `1.9 rad/s`) radial cutout of radius `lamp.radius * 1.48` out of the twilight layer using `BlendMode.dstOut`.
   - Any lamp toggled **OFF** by the player (`GameState.lampOverrides`) is omitted from `lampAnchors`, leaving its corner authentically dark.
   - Layered above `canvas.restore()`, each lit lamp paints a 3-tier golden halo: wide amber wash (`#FFD87A`/`#FFB24F`), mid honey pool (`#FFF1B3`/`#FFCB63`), and optional incandescent bulb core (`#FFFCE3`/`#FFDF85` when `strength >= 0.7`).
   - Night glow intensity scales smoothly with `GameSettings.nightWarmth` (`0.50`–`1.00`, default `0.85`).
   - A gentle radial twilight edge vignette (`max alpha 0.26`) frames the cutaway diorama.

### Expressive Filipino Chibi Character Design Rules
Source of truth: [`lib/rendering/character_painter.dart`](../lib/rendering/character_painter.dart)

- **Warm Filipino Skin & Ink Palette**: Maya `#F4CEB2`, Milo `#F8DAC3`, Paolo `#ECC1A0`; dark espresso hair `#473028` / `#5D4135` with warm sheen `#835E4C`; cocoa eyes `#3E2720` / `#6B4232`.
- **Distinct Silhouettes & Clothing**:
  - **Maya (Mom)**: '90s pastel *daster*/cardigan tinted by `MomStats.outfitColorHex`, soft house *tsinelas*, expressive props per pose (`sittingCouchPhone`, `sittingDeskBudget`, `cooking`, `wateringPlants`, `sweeping`, `laundry`, `carryingBayong`, `waving`).
  - **Milo (Toddler)**: rounded oversized chibi proportions, signature hair tuft, floating mood bubbles & Zzz sleep cues across `ToddlerPose` states (`toddling`, `playingBlocks`, `huggingPlushie`, `napping`, `waving`).
  - **Paolo (Husband)**: visible during morning (`<= 8:04 AM`, `minuteOfDay <= 484`) and evening (`>= 4:55 PM`, `minuteOfDay >= 1015`), matching his **8:00 AM–5:00 PM workday commute** with optional 5:00 PM *pabili* grocery delivery.
- **Lively Motion**: Gentle idle breathing bob (`2.4 rad/s`), bouncy walk cycle (`8.2 rad/s`), swaying chore poses, horizontal mirror flip for facing left/right, and soft contact shadows.

### F-Major Pentatonic Rhodes / Marimba Audio Design
Source of truth: [`lib/audio/cozy_audio_service.dart`](../lib/audio/cozy_audio_service.dart) and `assets/audio/*.wav`

- Synthesized locally via Python into valid **mono, 16-bit, 44.1 kHz PCM WAVs** with gentle low-pass warmth, soft attack/decay envelopes, and peak amplitude capped well below clipping (`0.40`–`0.56`).
- Tuned harmoniously around an **F-major pentatonic** palette inspired by warm Fender Rhodes electric piano and soft wooden marimba:

| File | Approx. Size | Duration | Musical / Foley Role |
| :--- | :--- | :--- | :--- |
| `bgm_lofi.wav` | 1.4 MB | 16.00 s | Seamless crossfaded Rhodes/marimba chord loop (peak `0.40`) |
| `tap.wav` | 13 KB | 0.14 s | Soft wooden/marimba UI tap (`0.72` gain) |
| `cook_simmer.wav` | 74 KB | 0.85 s | Gentle cozy pot bubble & shimmer (`0.85` gain) |
| `success_chime.wav` | 74 KB | 0.85 s | Warm ascending major triad chime (`0.90` gain) |
| `coin.wav` | 37 KB | 0.42 s | Bright soft bell ding for purchases & rewards (`0.85` gain) |
| `phone_ring.wav` | 78 KB | 0.90 s | Cozy pastel two-note ringtone (`0.88` gain) |
| `heart.wav` | 49 KB | 0.56 s | Sparkly ascending two-tone for love/toddler joy (`0.82` gain) |
| `level_up.wav` | 117 KB | 1.35 s | Uplifting pentatonic arpeggio (`0.95` gain) |

- Every `audioplayers` call inside `CozyAudioService` is wrapped in `try/catch` so headless browsers, widget tests, and audio-less emulators never crash. BGM/SFX toggles and volume sliders persist inside `GameSettings`.

---

## 4. Dual-Platform UX Architecture

Breakpoint source of truth: `HomeScreen.desktopBreakpoint = 840.0` ([`lib/screens/home_screen.dart`](../lib/screens/home_screen.dart))

| Dimension | Android Phone Portrait (`< 840px`) | MacBook / Wide Browser (`>= 840px`) |
| :--- | :--- | :--- |
| **Root Composition** | Full-width isometric room viewport + compact top HUD + room tabs + bottom **6-tab** dock | Side-by-side `Row`: left pane (HUD, Room Switcher, `RoomViewport`, **7-tab** dock) + framed right card (`clamp(380, 440)px`) |
| **Docked Sub-Apps** | Modal bottom sheets / peekable Phone & Laptop drawers | Nested `Navigator` using non-modal `_DockedPanelRoute extends OverlayRoute<void>` so `DecorShopSheet` Live Preview keeps the shop open beside the room, internal pops never close `HomeScreen`, and left-pane semantics remain visible (`0` `BlockSemantics`!) |
| **Live Desk Companion** | Accessible via Zen Mode toggle | Always visible on the default right pane (`CozyDeskCompanionPanel`): Pomodoro timer (`15 / 25 / 45` min presets), Family At-a-Glance, 3 Daily Quests, Quick Shortcuts, and `Focus: X` badge |
| **Zen Focus Mode** | Available on mobile via headphones HUD button | Full-bleed serene `RoomViewport` + compact top-left `Day · Time · Room` pill + floating bottom `ZenFocusOverlayBar` (`Start`/`Pause`, `Claim`, `Exit Zen`) |
| **Walkable Outings** | Vertical 50/50 split (`OutingWorldScreen`) | Wide `58%` walkable isometric world + `400px` framed right stall picker & checkout card |
| **Pacing Modes** | Identical across platforms: `Playable Days` (~6-min cozy days, `1x/2x`/pause) or `Cozy Check-In` (real-clock sync + `Live · Next` skip chip + *Welcome Back* catch-up dialog) | Identical across platforms |

---

## 5. Versioning & Asset Pipeline

### Illustrated Item Sprite Pipeline (`assets/images/items/`)
1. **Batch Sheet Generation (58 AI-Generated Watercolor Sprites)**: 11 cohesive sprite sheets (`2×2` at `1:1` aspect ratio and `3×2` at `3:2` aspect ratio) are generated via `generate_image` on pure `#FFFFFF` flat backgrounds with zero text, borders, or drop shadows across cells—matching the '90s Filipino pastel watercolor/gouache style. Covers all plants, appliances, furniture, lamps, TikTok storage containers, and 6 produce items.
2. **Matching Pastel Storybook Grocery Completion (18 Sprites)**: After image-generation quota hit its 5-hour cooldown on sheets 12–14, the remaining 18 grocery items (`broccoli`, `mango`, `spinach`, `chicken`, `eggs`, `pork`, `fish`, `beef`, `salmon`, `shrimp`, `tuna`, `milk`, `rice`, `oats`, `cocoa`, `pasta`, `sampalok_mix`, `detergent`) are rendered at `1024×1024` (4× supersampled RGBA, downsampled via Lanczos) with warm cocoa-brown outlines (`#4A3728`), soft pastel shading, subtle paper grain, and transparent backgrounds so all **76/76** sprites share one cohesive look (optional watercolor sheet upgrades queued for `v4.1`).
3. **Row-Major Naming Contract**: Each asset maps directly to its exact catalog/storage ID (`<id>.png`), totaling **76/76 illustrated item PNG sprites**:
   - **36** furniture items matching `FurnitureCatalog.all`
   - **10** appliances matching `AppliancesCatalog.all`
   - **24** groceries matching `GroceryCatalog.all` (6 AI-generated watercolor + 18 matching pastel storybook)
   - **6** storage organizer illustrations (`container_egg_tray`, `container_crisper_bin`, `container_freezer_tub`, `container_milk_caddy`, `container_glass_jar`, `container_tupperware`)
4. **Slicing & Background Removal (`slice_assets.py`)**:
   - Splits each sheet evenly by `cols × rows`.
   - Applies corner-seeded BFS flood-fill (brightness `> 238`, saturation `< 24`) with a soft `2px` border feather so exterior white disappears cleanly **without** erasing bright interior whites (eggs, milk bottles, cloud lamp, white fridge bodies).
   - Tightly crops, scales proportionally, centers (bottom-aligned for standing objects, centered for groceries), and outputs `256×256` RGBA PNGs (`optimize=True`) to `assets/images/items/<id>.png`.
5. **Validation**: Every output PNG is verified for existence, `RGBA` mode, `256×256` dimensions, transparent corners (`alpha < 10`), and `> 10%` opaque coverage, then visually checked against `#C89B6E` honey-wood and `#FFF8EE` warm cream contact sheets.
6. **Flutter Asset Declaration**: Listed under `flutter.assets` in `pubspec.yaml` (`assets/audio/`, `assets/images/`, `assets/images/items/`).

### Versioning Convention
- Feature generations are documented semantically as **`v1.0.0`**, **`v2.0.0`**, **`v3.0.0`**, **`v4.0.0`** in [`docs/CHANGELOG.md`](CHANGELOG.md) and [`docs/FEATURES_IMPLEMENTED.md`](FEATURES_IMPLEMENTED.md):
  - **Major (`X.0.0`)**: New gameplay pillars, visual overhauls, or platform modes.
  - **Minor (`4.X.0`)**: Polish packs, new recipes/furniture/events, UX enhancements.
  - **Patch (`4.0.X`)**: Bug fixes, balance tweaks, asset re-slices.
- **Note on `pubspec.yaml`**: `pubspec.yaml` currently holds `version: 1.0.0+1` (propagated to Android `versionName` / `versionCode`). Future Play Store and tagged releases should bump `version: <major>.<minor>.<patch>+<buildNumber>` alongside updating `docs/CHANGELOG.md` and `docs/FEATURES_IMPLEMENTED.md`.
