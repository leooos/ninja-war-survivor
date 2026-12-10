#!/usr/bin/env bash
# Smoke-check a Godot Android debug APK: exists, non-empty, recognizable ZIP/APK structure.
# Does NOT install on a device/emulator (optional locally; not required in CI).
# Usage:
#   ./scripts/tools/smoke_android_export.sh [build/android/ninja-war-survivor-debug.apk]
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
APK="${1:-$ROOT/build/android/ninja-war-survivor-debug.apk}"
MIN_BYTES="${SMOKE_APK_MIN_BYTES:-1048576}" # 1 MiB — Godot APKs are typically tens of MB

echo "Smoke: checking Android APK at $APK"

test -f "$APK" || { echo "Missing APK: $APK" >&2; exit 1; }
test -s "$APK" || { echo "APK is empty: $APK" >&2; exit 1; }

SIZE="$(wc -c <"$APK" | tr -d ' ')"
if (( SIZE < MIN_BYTES )); then
  echo "APK too small (${SIZE} bytes < ${MIN_BYTES}): $APK" >&2
  exit 1
fi

# ZIP/APK local file header magic: PK\x03\x04 (or PK\x05\x06 empty / PK\x07\x08 spanned)
python3 - "$APK" <<'PY'
import sys
path = sys.argv[1]
with open(path, "rb") as f:
    magic = f.read(4)
if magic[:2] != b"PK":
    print(f"{path} is not a ZIP/APK (magic={magic!r})", file=sys.stderr)
    sys.exit(1)
print(f"ZIP magic OK: {magic!r}")
PY

# Recognizable APK entries (Godot template packs these).
# Avoid `echo "$LISTING" | grep -q` under pipefail: large APK listings (animated pack)
# make grep -q close the pipe early → SIGPIPE on echo → false "missing" failures.
LISTING="$(unzip -l "$APK")"
apk_has() {
  grep -E "$1" <<<"$LISTING" >/dev/null
}
apk_has 'AndroidManifest\.xml' || {
  echo "APK missing AndroidManifest.xml" >&2
  head -40 <<<"$LISTING" >&2 || true
  exit 1
}
apk_has 'classes\.dex' || {
  echo "APK missing classes.dex" >&2
  exit 1
}
# Native libs from Godot android_debug template (arm64-v8a for our preset).
apk_has 'lib/.+/libgodot_android\.so|lib/.+/libgodot\.so' || {
  echo "APK missing Godot native library under lib/" >&2
  exit 1
}

echo "Smoke OK: APK ${SIZE} bytes + AndroidManifest.xml + classes.dex + libgodot"
ls -lh "$APK"
