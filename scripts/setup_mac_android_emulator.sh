#!/usr/bin/env bash
# ==============================================================================
# Tahanan: Cozy Mom Life — MacBook Android Emulator Setup & Launcher
# ==============================================================================
# Safe, idempotent macOS setup script supporting Apple Silicon (arm64-v8a) and
# Intel (x86_64) Macs. Installs Homebrew/Java 17/Android CLI tools if missing,
# provisions a Pixel 7 API 35 AVD named "TahananPhone", downloads (or accepts a
# local) app-release.apk, boots the emulator, installs, and launches the app.
#
# Usage:
#   bash scripts/setup_mac_android_emulator.sh
#   bash scripts/setup_mac_android_emulator.sh /path/to/app-release.apk
# ==============================================================================
set -euo pipefail

AVD_NAME="TahananPhone"
DEVICE_PROFILE="pixel_7"
API_PLATFORM="platforms;android-35"
APP_ID="com.tahanan.cozymom"
MAIN_ACTIVITY="com.tahanan.cozymom/.MainActivity"
APK_URL="https://github.com/mark-ai-0420/tahanan-cozy-mom/releases/latest/download/app-release.apk"
DEFAULT_APK_DEST="/tmp/tahanan-app-release.apk"
BOOT_TIMEOUT_SECONDS=180

log() {
  printf '\n[Tahanan Setup] %s\n' "$1"
}

fail() {
  printf '\n[Tahanan Setup] ERROR: %s\n' "$1" >&2
  exit 1
}

# 1. Verify macOS and select matching Android system image ABI
if [[ "$(uname -s)" != "Darwin" ]]; then
  fail "This script is designed for macOS (Darwin). Detected: $(uname -s)."
fi

ARCH="$(uname -m)"
case "$ARCH" in
  arm64)
    SYS_IMG="system-images;android-35;google_apis;arm64-v8a"
    ;;
  x86_64)
    SYS_IMG="system-images;android-35;google_apis;x86_64"
    ;;
  *)
    fail "Unsupported macOS CPU architecture: $ARCH (expected arm64 or x86_64)."
    ;;
esac

log "Detected macOS ($ARCH) -> using system image: $SYS_IMG"

# 2. Ensure Homebrew is installed and loaded into PATH
if ! command -v brew >/dev/null 2>&1; then
  if [[ -x /opt/homebrew/bin/brew ]]; then
    eval "$(/opt/homebrew/bin/brew shellenv)"
  elif [[ -x /usr/local/bin/brew ]]; then
    eval "$(/usr/local/bin/brew shellenv)"
  else
    log "Homebrew not found. Installing Homebrew..."
    NONINTERACTIVE=1 /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    if [[ -x /opt/homebrew/bin/brew ]]; then
      eval "$(/opt/homebrew/bin/brew shellenv)"
    elif [[ -x /usr/local/bin/brew ]]; then
      eval "$(/usr/local/bin/brew shellenv)"
    else
      fail "Homebrew installation finished, but 'brew' was not found on PATH."
    fi
  fi
fi

BREW_PREFIX="$(brew --prefix)"
log "Homebrew ready at $BREW_PREFIX"

# 3. Ensure OpenJDK 17 is installed and configure JAVA_HOME
if ! brew list openjdk@17 >/dev/null 2>&1; then
  log "Installing OpenJDK 17..."
  brew install openjdk@17
fi

JDK_HOME="$BREW_PREFIX/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home"
if [[ ! -d "$JDK_HOME" ]]; then
  JDK_HOME="$BREW_PREFIX/opt/openjdk@17"
fi
export JAVA_HOME="$JDK_HOME"
export PATH="$JAVA_HOME/bin:$PATH"
log "JAVA_HOME set to $JAVA_HOME"

# 4. Ensure Android command-line tools cask is installed
if ! brew list --cask android-commandlinetools >/dev/null 2>&1; then
  log "Installing android-commandlinetools via Homebrew cask..."
  brew install --cask android-commandlinetools
fi

# 5. Configure ANDROID_HOME and locate sdkmanager / avdmanager cleanly
export ANDROID_HOME="$HOME/Library/Android/sdk"
export ANDROID_SDK_ROOT="$ANDROID_HOME"
mkdir -p "$ANDROID_HOME"

CMDLINE_BIN=""
for candidate in \
  "$ANDROID_HOME/cmdline-tools/latest/bin" \
  "$BREW_PREFIX/share/android-commandlinetools/cmdline-tools/latest/bin" \
  "/opt/homebrew/share/android-commandlinetools/cmdline-tools/latest/bin" \
  "/usr/local/share/android-commandlinetools/cmdline-tools/latest/bin"; do
  if [[ -x "$candidate/sdkmanager" && -x "$candidate/avdmanager" ]]; then
    CMDLINE_BIN="$candidate"
    break
  fi
done

if [[ -n "$CMDLINE_BIN" ]]; then
  export PATH="$CMDLINE_BIN:$PATH"
fi

if ! command -v sdkmanager >/dev/null 2>&1 || ! command -v avdmanager >/dev/null 2>&1; then
  fail "sdkmanager or avdmanager not found. Please check your android-commandlinetools install."
fi

export PATH="$ANDROID_HOME/emulator:$ANDROID_HOME/platform-tools:$PATH"
log "ANDROID_HOME set to $ANDROID_HOME"

# 6. Accept SDK licenses non-interactively
log "Accepting Android SDK licenses..."
yes | sdkmanager --sdk_root="$ANDROID_HOME" --licenses >/dev/null || true

# 7. Install platform-tools, emulator, Android 35 platform, and system image
log "Installing platform-tools, emulator, $API_PLATFORM, and $SYS_IMG..."
sdkmanager --sdk_root="$ANDROID_HOME" \
  "platform-tools" \
  "emulator" \
  "$API_PLATFORM" \
  "$SYS_IMG"

# 8. Create Pixel 7 AVD "TahananPhone" if it does not already exist
if avdmanager list avd -c | grep -qx "$AVD_NAME"; then
  log "AVD '$AVD_NAME' already exists — reusing it."
else
  log "Creating Pixel 7 AVD '$AVD_NAME'..."
  echo "no" | avdmanager create avd -n "$AVD_NAME" -k "$SYS_IMG" -d "$DEVICE_PROFILE" --force
fi

# 9. Resolve APK path (optional $1 argument, otherwise download latest release)
if [[ $# -ge 1 && -n "${1}" ]]; then
  APK_PATH="$1"
  [[ -f "$APK_PATH" ]] || fail "Provided APK file does not exist: $APK_PATH"
  log "Using local APK: $APK_PATH"
else
  APK_PATH="$DEFAULT_APK_DEST"
  log "Downloading latest release APK to $APK_PATH..."
  curl -fSL --retry 3 -o "$APK_PATH" "$APK_URL"
fi

[[ -s "$APK_PATH" ]] || fail "APK file is missing or empty: $APK_PATH"

# 10. Start the emulator in background unless an emulator is already running
EMU_BIN="$ANDROID_HOME/emulator/emulator"
[[ -x "$EMU_BIN" ]] || fail "Android emulator binary not found at $EMU_BIN"

adb start-server >/dev/null 2>&1 || true

if adb devices | awk '$1 ~ /^emulator-/ && $2 == "device" { found=1 } END { exit !found }'; then
  log "An Android emulator is already running — reusing it."
else
  log "Launching emulator '$AVD_NAME' in the background..."
  nohup "$EMU_BIN" -avd "$AVD_NAME" >/dev/null 2>&1 &
fi

# 11. Wait for device connection and full Android boot completion
log "Waiting for emulator device to come online..."
adb wait-for-device

log "Waiting for Android OS boot to complete (timeout: ${BOOT_TIMEOUT_SECONDS}s)..."
ELAPSED=0
while true; do
  BOOT_STATE="$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r' || true)"
  if [[ "$BOOT_STATE" == "1" ]]; then
    break
  fi
  if (( ELAPSED >= BOOT_TIMEOUT_SECONDS )); then
    fail "Timed out waiting for '$AVD_NAME' to finish booting."
  fi
  sleep 2
  ELAPSED=$((ELAPSED + 2))
done

# Wake/unlock screen politely in case the lock screen appears
adb shell input keyevent 82 >/dev/null 2>&1 || true

# 12. Install and launch Tahanan: Cozy Mom Life
log "Installing APK: $APK_PATH"
adb install -r "$APK_PATH"

log "Launching $MAIN_ACTIVITY..."
adb shell am start -n "$MAIN_ACTIVITY"

cat <<EOF

==============================================================================
  Tahanan: Cozy Mom Life is running on '$AVD_NAME'! 🏡
==============================================================================
  Optional tip: To use 'adb' and 'emulator' directly in future Terminal
  sessions, add these lines to your ~/.zshrc:

    export ANDROID_HOME="\$HOME/Library/Android/sdk"
    export PATH="\$ANDROID_HOME/emulator:\$ANDROID_HOME/platform-tools:\$PATH"

  To re-launch with a newer APK later, run:
    bash scripts/setup_mac_android_emulator.sh
    # or:
    bash scripts/setup_mac_android_emulator.sh /path/to/app-release.apk
==============================================================================
EOF
