#!/usr/bin/env bash
# Headless Godot 4.3 Android debug APK export for ninja-war-survivor (smoke).
# Usage (from repo root):
#   ./scripts/tools/export_android.sh
# Optional env:
#   GODOT_BIN              path to Godot 4.3+ binary (default: godot on PATH)
#   GODOT_VERSION          e.g. 4.3 (used when downloading)
#   INSTALL_GODOT=1        download Godot + export templates into .tools/ if missing
#   INSTALL_ANDROID_SDK=1  download Android cmdline-tools + platform/build-tools into .tools/
#   ANDROID_SDK_ROOT       existing SDK (default: .tools/android-sdk when installing)
#   JAVA_HOME              JDK home (Godot 4.3 expects OpenJDK 17)
#   EXPORT_OUT             output APK path (default: build/android/ninja-war-survivor-debug.apk)
#
# Lean CI path: official templates + non-Gradle debug APK (arm64-v8a). No device / emulator.
# SDK packages (when INSTALL_ANDROID_SDK=1):
#   cmdline-tools (commandlinetools-linux-11076708_latest.zip)
#   platform-tools, build-tools;34.0.0, platforms;android-34
# NDK/CMake intentionally omitted (gradle_build/use_gradle_build=false).
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$ROOT"

GODOT_VERSION="${GODOT_VERSION:-4.3}"
EXPORT_OUT="${EXPORT_OUT:-build/android/ninja-war-survivor-debug.apk}"
PRESET_NAME="Android"
TOOLS_DIR="${TOOLS_DIR:-$ROOT/.tools}"
GODOT_BIN="${GODOT_BIN:-}"
ANDROID_SDK_ROOT="${ANDROID_SDK_ROOT:-${ANDROID_HOME:-}}"
# Pin cmdline-tools zip (Google Android repository). Bump intentionally if needed.
CMDLINE_TOOLS_ZIP="${CMDLINE_TOOLS_ZIP:-commandlinetools-linux-11076708_latest.zip}"
ANDROID_BUILD_TOOLS="${ANDROID_BUILD_TOOLS:-34.0.0}"
ANDROID_PLATFORM="${ANDROID_PLATFORM:-android-34}"

download_godot_if_needed() {
  local bin_dir="$TOOLS_DIR/godot-${GODOT_VERSION}"
  local bin="$bin_dir/Godot_v${GODOT_VERSION}-stable_linux.x86_64"
  local templates_dir="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/${GODOT_VERSION}.stable"
  local base_url="https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}-stable"

  mkdir -p "$bin_dir"
  if [[ ! -x "$bin" ]]; then
    echo "Downloading Godot ${GODOT_VERSION} linux.x86_64..."
    curl -fsSL -o "$bin_dir/godot.zip" "$base_url/Godot_v${GODOT_VERSION}-stable_linux.x86_64.zip"
    unzip -o "$bin_dir/godot.zip" -d "$bin_dir"
    chmod +x "$bin"
    rm -f "$bin_dir/godot.zip"
  fi

  if [[ ! -f "$templates_dir/android_debug.apk" ]]; then
    echo "Downloading Godot ${GODOT_VERSION} export templates (includes Android)..."
    local tmp
    tmp="$(mktemp -d)"
    curl -fsSL -o "$tmp/templates.tpz" "$base_url/Godot_v${GODOT_VERSION}-stable_export_templates.tpz"
    unzip -o "$tmp/templates.tpz" -d "$tmp"
    mkdir -p "$templates_dir"
    cp -a "$tmp/templates/." "$templates_dir/"
    rm -rf "$tmp"
  fi

  if [[ ! -f "$templates_dir/android_debug.apk" ]]; then
    echo "Android debug template missing under $templates_dir" >&2
    exit 1
  fi

  GODOT_BIN="$bin"
}

resolve_godot() {
  if [[ -n "$GODOT_BIN" && -x "$GODOT_BIN" ]]; then
    return
  fi
  if command -v godot >/dev/null 2>&1; then
    GODOT_BIN="$(command -v godot)"
    return
  fi
  if [[ "${INSTALL_GODOT:-0}" == "1" ]]; then
    download_godot_if_needed
    return
  fi
  echo "Godot binary not found. Install Godot ${GODOT_VERSION}+ or re-run with INSTALL_GODOT=1." >&2
  exit 1
}

resolve_java() {
  if [[ -n "${JAVA_HOME:-}" && -x "${JAVA_HOME}/bin/java" ]]; then
    export PATH="${JAVA_HOME}/bin:${PATH}"
    return
  fi
  if command -v java >/dev/null 2>&1; then
    # Prefer an explicit JDK 17 home when available (Godot 4.3 docs).
    local candidate
    for candidate in \
      /usr/lib/jvm/temurin-17-jdk-amd64 \
      /usr/lib/jvm/java-17-openjdk-amd64 \
      /usr/lib/jvm/java-17-openjdk \
      "${JAVA_HOME:-}"
    do
      if [[ -n "$candidate" && -x "$candidate/bin/java" ]]; then
        export JAVA_HOME="$candidate"
        export PATH="${JAVA_HOME}/bin:${PATH}"
        return
      fi
    done
    # Fall back to whatever java is on PATH (resolve JAVA_HOME via java.home).
    JAVA_HOME="$(java -XshowSettings:properties -version 2>&1 | sed -n 's/.*java.home = //p' | head -1)"
    export JAVA_HOME
    return
  fi
  echo "Java not found. Install OpenJDK 17 and set JAVA_HOME." >&2
  exit 1
}

install_android_sdk_if_needed() {
  local sdk_root="${ANDROID_SDK_ROOT:-$TOOLS_DIR/android-sdk}"
  local cmdline_dir="$sdk_root/cmdline-tools/latest"
  local sdkmanager="$cmdline_dir/bin/sdkmanager"

  mkdir -p "$sdk_root"
  if [[ ! -x "$sdkmanager" ]]; then
    echo "Downloading Android cmdline-tools (${CMDLINE_TOOLS_ZIP})..."
    local tmp
    tmp="$(mktemp -d)"
    curl -fsSL -o "$tmp/cmdline-tools.zip" \
      "https://dl.google.com/android/repository/${CMDLINE_TOOLS_ZIP}"
    mkdir -p "$sdk_root/cmdline-tools"
    unzip -o "$tmp/cmdline-tools.zip" -d "$tmp"
    # Zip root is "cmdline-tools/"; install as cmdline-tools/latest for sdkmanager layout.
    rm -rf "$cmdline_dir"
    mv "$tmp/cmdline-tools" "$cmdline_dir"
    rm -rf "$tmp"
  fi

  sdkmanager="$cmdline_dir/bin/sdkmanager"
  if [[ ! -x "$sdkmanager" ]]; then
    echo "sdkmanager not found at $sdkmanager" >&2
    exit 1
  fi

  export ANDROID_SDK_ROOT="$sdk_root"
  export ANDROID_HOME="$sdk_root"
  export PATH="$cmdline_dir/bin:$sdk_root/platform-tools:$PATH"

  echo "Accepting Android SDK licenses (non-interactive)..."
  yes | "$sdkmanager" --sdk_root="$sdk_root" --licenses >/tmp/nws-android-sdk-licenses.log 2>&1 || true

  echo "Installing Android SDK packages: platform-tools build-tools;${ANDROID_BUILD_TOOLS} platforms;${ANDROID_PLATFORM}"
  "$sdkmanager" --sdk_root="$sdk_root" \
    "platform-tools" \
    "build-tools;${ANDROID_BUILD_TOOLS}" \
    "platforms;${ANDROID_PLATFORM}"

  ANDROID_SDK_ROOT="$sdk_root"
  ANDROID_HOME="$sdk_root"
}

resolve_android_sdk() {
  if [[ -n "$ANDROID_SDK_ROOT" && -d "$ANDROID_SDK_ROOT" ]]; then
    export ANDROID_HOME="$ANDROID_SDK_ROOT"
    return
  fi
  if [[ -n "${ANDROID_HOME:-}" && -d "${ANDROID_HOME}" ]]; then
    ANDROID_SDK_ROOT="$ANDROID_HOME"
    return
  fi
  if [[ "${INSTALL_ANDROID_SDK:-0}" == "1" ]]; then
    install_android_sdk_if_needed
    return
  fi
  echo "Android SDK not found. Set ANDROID_SDK_ROOT / ANDROID_HOME or re-run with INSTALL_ANDROID_SDK=1." >&2
  exit 1
}

ensure_debug_keystore() {
  local keystore="${GODOT_ANDROID_KEYSTORE_DEBUG_PATH:-$HOME/.android/debug.keystore}"
  mkdir -p "$(dirname "$keystore")"
  if [[ ! -f "$keystore" ]]; then
    echo "Creating debug keystore at $keystore"
    keytool -genkeypair -v \
      -keystore "$keystore" \
      -storepass android \
      -keypass android \
      -alias androiddebugkey \
      -keyalg RSA \
      -keysize 2048 \
      -validity 10000 \
      -dname "CN=Android Debug,O=Android,C=US" \
      -deststoretype pkcs12
  fi
  export GODOT_ANDROID_KEYSTORE_DEBUG_PATH="$keystore"
  export GODOT_ANDROID_KEYSTORE_DEBUG_USER="${GODOT_ANDROID_KEYSTORE_DEBUG_USER:-androiddebugkey}"
  export GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD="${GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD:-android}"
}

write_editor_settings() {
  # Godot 4.3+ stores editor settings per minor version (editor_settings-4.3.tres).
  local settings_dir="${XDG_CONFIG_HOME:-$HOME/.config}/godot"
  local settings_file="$settings_dir/editor_settings-${GODOT_VERSION}.tres"
  mkdir -p "$settings_dir"
  cat >"$settings_file" <<EOF
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/java_sdk_path = "${JAVA_HOME}"
export/android/android_sdk_path = "${ANDROID_SDK_ROOT}"
export/android/debug_keystore = "${GODOT_ANDROID_KEYSTORE_DEBUG_PATH}"
export/android/debug_keystore_user = "${GODOT_ANDROID_KEYSTORE_DEBUG_USER}"
export/android/debug_keystore_pass = "${GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD}"
export/android/force_system_user = false
export/android/timestamping_authority_url = ""
export/android/shutdown_adb_on_exit = true
EOF
  echo "Wrote Godot editor settings: $settings_file"
}

resolve_godot
resolve_java
resolve_android_sdk
ensure_debug_keystore
write_editor_settings

if [[ ! -f "$ROOT/export_presets.cfg" ]]; then
  echo "Missing export_presets.cfg (Android preset required)." >&2
  exit 1
fi
if ! grep -q 'name="Android"' "$ROOT/export_presets.cfg"; then
  echo "export_presets.cfg missing Android preset (name=\"Android\")." >&2
  exit 1
fi

OUT_DIR="$(dirname "$EXPORT_OUT")"
mkdir -p "$OUT_DIR"
touch "$ROOT/build/.gdignore"

echo "Using Godot: $GODOT_BIN"
"$GODOT_BIN" --version || true
echo "JAVA_HOME=$JAVA_HOME"
echo "ANDROID_SDK_ROOT=$ANDROID_SDK_ROOT"

echo "Importing project assets (headless)..."
"$GODOT_BIN" --headless --path "$ROOT" --import || true

# Fresh export folder (preserve .gdignore at build/)
find "$OUT_DIR" -mindepth 1 -maxdepth 1 ! -name '.gdignore' -exec rm -rf {} +

echo "Exporting preset '${PRESET_NAME}' (debug) → ${EXPORT_OUT}"
"$GODOT_BIN" --headless --path "$ROOT" --export-debug "${PRESET_NAME}" "$EXPORT_OUT"

if [[ ! -f "$EXPORT_OUT" ]]; then
  echo "Export failed: ${EXPORT_OUT} not created." >&2
  exit 1
fi

echo "Export OK: ${EXPORT_OUT}"
ls -lh "$EXPORT_OUT"
