# Testing & MacBook Setup — Tahanan: Cozy Mom Life

Whether you want to play in five seconds with zero downloads or test the real Android app inside a phone window on your **MacBook**, follow one of the three options below.

---

## Option 1 — Instant Browser Play (Zero Install, Recommended First!)

This is the fastest way to try Tahanan on your MacBook:

1. Open **Google Chrome** or **Safari**.
2. Visit the live web build:  
   **https://mark-ai-0420.github.io/tahanan-cozy-mom/**
3. Click **Start New Family** (or **Continue Family** if you already played in this browser).

### Preview the Android Phone Layout Inside Chrome
You can test **both** the wide MacBook view and the portrait Android phone layout without installing an emulator:

1. Open https://mark-ai-0420.github.io/tahanan-cozy-mom/ in Chrome.
2. Press **`Cmd + Option + I`** to open DevTools.
3. Click the **Toggle Device Toolbar** icon (phone/tablet icon in the top-left of DevTools, or press **`Cmd + Shift + M`**).
4. Set the size at the top to **`412 × 915`** (typical Android phone portrait).
5. Refresh once if needed (`Cmd + R`). You should see the portrait phone layout with the bottom dock and zero side panel!
6. Turn off the Device Toolbar to jump right back to the **MacBook Desk Companion** side-by-side layout.

> Your browser automatically saves your family locally in `localStorage`—zero accounts, zero ads, and offline-friendly after loading.

---

## Option 2 — Automated MacBook Android Phone Emulator (One Command)

Want to test the **actual Android APK** on a virtual Pixel 7 phone right on your MacBook? We included a safe, repeatable script that sets everything up for you—supporting both **Apple Silicon** (M1/M2/M3/M4, `arm64-v8a`) and **Intel** Macs (`x86_64`).

### What to Run
Open **Terminal** on your MacBook inside the project folder and run:

```bash
bash scripts/setup_mac_android_emulator.sh
```

Want to install a specific local APK file instead of downloading the latest release? Pass its path:

```bash
bash scripts/setup_mac_android_emulator.sh /path/to/app-release.apk
```

### What the Script Installs & Does (Automatically)
1. Confirms you are on macOS (`Darwin`) and picks the right CPU image (`arm64-v8a` for Apple Silicon, `x86_64` for Intel).
2. Ensures **Homebrew**, **OpenJDK 17 (`openjdk@17`)**, and **`android-commandlinetools`** are installed.
3. Configures `ANDROID_HOME="$HOME/Library/Android/sdk"` and accepts Android SDK licenses automatically.
4. Installs `platform-tools` (`adb`), `emulator`, `platforms;android-35`, and the API 35 Google APIs system image.
5. Creates a Pixel 7 virtual phone named **`TahananPhone`** (skips creation if it already exists, so re-runs are fast!).
6. Downloads the latest release APK from:  
   `https://mark-ai-0420.github.io/tahanan-cozy-mom/downloads/app-release.apk`  
   into `/tmp/tahanan-app-release.apk` (unless you passed a local APK path).
7. Boots **`TahananPhone`**, waits for Android to finish starting, installs the APK with `adb install -r`, and launches **Tahanan: Cozy Mom Life** (`com.tahanan.cozymom/.MainActivity`).

> First run takes roughly 5–10 minutes depending on your internet speed (it downloads the Android emulator image once). Every run after that takes only seconds!

---

## Option 3 — Manual Android Studio GUI Setup

Prefer a visual interface instead of Terminal scripts?

1. Download and install **Android Studio** for Mac (Apple Silicon or Intel build) from https://developer.android.com/studio.
2. Open Android Studio → finish the default Setup Wizard (it installs Android SDK, `platform-tools`, and the Emulator).
3. Open **Tools → Device Manager** → click **+** (**Create Virtual Device**).
4. Choose **Pixel 7** → click **Next**.
5. Pick **API 35 (Android 15)** (`arm64-v8a` on M-series Macs, `x86_64` on Intel) → click **Download** if needed → **Finish**.
6. Click the **Play (▶)** button next to your virtual phone and wait for the Android home screen to appear.
7. Download **`app-release.apk`** from https://mark-ai-0420.github.io/tahanan-cozy-mom/downloads/app-release.apk.
8. **Drag and drop** the downloaded `.apk` file straight onto the running emulator phone screen! It installs automatically.
9. Tap the **Tahanan: Cozy Mom Life** icon on the emulator home screen to launch.

---

## Troubleshooting

| Symptom | Fix |
| :--- | :--- |
| **Emulator won't start / virtualization error** | On Apple Silicon Macs, ensure macOS is up to date (Hypervisor.framework is built in). On Intel Macs, make sure no conflicting VM hypervisor is blocking acceleration, and close heavy apps to free RAM (emulators love 4+ GB free). |
| **`adb: command not found` or `sdkmanager: command not found`** | Add Android tools to your `~/.zshrc`, then restart Terminal:<br>`export ANDROID_HOME="$HOME/Library/Android/sdk"`<br>`export PATH="$ANDROID_HOME/emulator:$ANDROID_HOME/platform-tools:$PATH"` |
| **`adb devices` is empty or says `offline`** | Wait 30–60 seconds while the emulator finishes booting. If it stays stuck, run `adb kill-server && adb start-server` and re-check `adb devices`. |
| **macOS Gatekeeper blocks a downloaded tool or script** | If running a copied `.sh` file says permission denied, run `chmod +x scripts/setup_mac_android_emulator.sh`. If macOS warns about an app from the internet, open **System Settings → Privacy & Security** and click **Open Anyway** (only for official tools you trust like Android Studio). |
| **Script hangs waiting for boot** | Close any frozen emulator window, re-run `bash scripts/setup_mac_android_emulator.sh`, or open Android Studio Device Manager to see if disk space is low (keep at least ~10 GB free for SDK + AVD images). |
| **Want a real Android phone instead?** | Download `app-release.apk` from [Direct APK Download](https://mark-ai-0420.github.io/tahanan-cozy-mom/downloads/app-release.apk) onto your Android phone, tap the file, allow "Install unknown apps" for your browser/Files app when prompted, and launch! |

---

## Feedback Checklist (What to Test First!)

Take 5–10 minutes to explore and jot down anything that feels confusing, buggy, or extra delightful:

### 1. Visuals, Weather & Cozy Vibe (`v5.0.0`)
- [ ] Do all **76 / 76 AI watercolor** furniture, appliance, plant, and grocery sprites look crisp with **zero white boxes** or awkward cropping on warm wood/cream backgrounds?
- [ ] Are Maya, Milo, and Paolo easy to read during morning sunlight, golden sunset, and lamp-lit nighttime (including the ceiling pendant canopy sway and porch bulb glow)?
- [ ] Toggle **Cycle Weather** in **Settings** (`sunny`, `breezy`, `rainy`) and confirm rain droplets on the *capiz* window plus matching ambient birds/crickets/rain loops.
- [ ] Does toggling a lamp off leave that corner darker at night while other lit lamps stay warm?
- [ ] Are BGM, ambient sounds, and SFX pleasant and easy to toggle in **Settings**?

### 2. Restocking Flow (TikTok ASMR Fridge / Freezer / Pantry)
- [ ] On Day 1, open the unpacked starter bag (`eggs`, `sayote`, `malunggay`, `mango`, `milk`) and stock items into containers—try `Place all ×N`, the rolling 10-slot egg tray, and staggered `Auto-Sort` / `Tidy Misplaced ✨`.
- [ ] Can you freely place items anywhere (even unconventional spots, with a gentle amber nudge) AND spot the **"Perfect Chill!"** reward when putting items in their ideal container?
- [ ] After buying groceries at the *Palengke* (or getting Paolo's 5:00 PM delivery), do items show up both for **cooking** and inside the **unpacked bag**?
- [ ] Does emptying the unpacked bag award the Restock Bonus (`+₱80` & `+25 XP`) and unlock the keepsake memory?

### 3. Home Decor, Owned Inventory & Budget Apps
- [ ] Buy a piece of furniture or appliance—does **Live Preview** appear before buying, and do `50% Trade-In` pills show when upgrading from `twin_tub_washer` or `stick_vacuum`?
- [ ] Store an owned item and re-place/rotate/move it between rooms, confirming it persists after reloading the app/browser.
- [ ] Test the **Laptop / Paper Notebook** (`Safe to Spend`, animated *alkansya* deposit/withdraw, `PAID` rubber stamp sound & animation, one-time **TahananOS** boot splash on buying `cozy_laptop`).
- [ ] Tap a **Polaroid** in Phone → Album to open the lightbox dialog.

### 4. Pacing Modes & Daily Flow
- [ ] Try **Playable Days** (`~6 min/day at 1×`): pause, `1× / 2× / 3×` speed cycle, cook a dish (try `Serve Family Dinner`, `Eat`, or `Date Night`), pack Paolo's *baon*, and end a day to inspect the Day Summary (`xpEarnedToday` + payday envelope preview).
- [ ] Switch to **Cozy Check-In** in **Settings → Daily Pace**: confirm the `Live`/`Freeze` + `Sync Now` chips appear and check the *Welcome Back* recap when returning later.
- [ ] Take a trip to the walkable **Palengke** (`eggs` in `Suki Pantry Racks`) and **Appliance Store**—confirm smooth aisle pathfinding and left-pane-scoped toasts.

### 5. MacBook vs. Phone Layout
- [ ] **MacBook wide view (`>= 840px`)**: Confirm **clean single headers** (no duplicate `×` buttons!) when all 7 docked right-pane screens open, and verify `Quick Shortcuts` fit above the fold at `1280×800`.
- [ ] **Zen Focus Mode**: Toggle the headphones icon, start a Pomodoro (`15 / 25 / 45m`), verify `Claim` gates at `>= 50%` elapsed (`4/day` cap), and confirm `Focus: 1` persists after refresh.
- [ ] **Android Phone portrait (`412×915` or emulator)**: Any clipped labels, cramped buttons, or text overflow? Confirm `Move Into Tahanan` is reachable above the fold on small screens.
