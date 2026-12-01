#!/usr/bin/env bash
# Signed release AAB + APK for Trey. Injects keystore into export_presets.cfg,
# then restores the committed file so passwords never get committed.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

GODOT="${GODOT:-/workspace/apkbuild/Godot_v4.3-stable_linux.x86_64}"
export JAVA_HOME="${JAVA_HOME:-/workspace/apkbuild/jdk}"
export ANDROID_HOME="${ANDROID_HOME:-/workspace/apkbuild/sdk}"
export ANDROID_SDK_ROOT="$ANDROID_HOME"
export PATH="$JAVA_HOME/bin:$ANDROID_HOME/build-tools/35.0.0:$ANDROID_HOME/build-tools/34.0.0:$PATH"

KEYS="$ROOT/keys"
STORE="$KEYS/trey-release.keystore"
PASSFILE="$KEYS/keystore.pass"
ALIAS="trey"
PRESET="$ROOT/export_presets.cfg"
BACKUP="$ROOT/export_presets.cfg.buildbak"
OUT_DIR="$ROOT/build/android"
AAB="$OUT_DIR/trey-release.aab"
APK="$OUT_DIR/trey-release.apk"
PLUGIN_CFG="$ROOT/addons/admob/android/config.gd"

"$ROOT/tools/gen-keystore.sh"

if [[ ! -f "$STORE" || ! -f "$PASSFILE" ]]; then
  echo "Missing keystore or password file." >&2
  exit 1
fi

mkdir -p "$OUT_DIR"

# Keep APPLICATION_ID in the plugin in sync with config/ads.gd (the one user-facing file).
python3 - "$PLUGIN_CFG" << 'PY'
import re, sys, pathlib
# Parse AdsConfig.app_id() equivalent from config/ads.gd
src = pathlib.Path("config/ads.gd").read_text()
def const(name):
    m = re.search(rf'const {name} := "([^"]*)"', src)
    return m.group(1) if m else ""
use_test = "const USE_TEST_ADS := true" in src
app = const("TEST_APP_ID") if use_test or const("APP_ID") == "" else const("APP_ID")
cfg = pathlib.Path(sys.argv[1])
text = cfg.read_text()
text2, n = re.subn(
    r'const APPLICATION_ID := "[^"]*"',
    f'const APPLICATION_ID := "{app}"',
    text,
    count=1,
)
if n:
    cfg.write_text(text2)
    print("Synced AdMob APPLICATION_ID into addons/admob/android/config.gd")
else:
    print("Warning: could not patch APPLICATION_ID", file=sys.stderr)
PY

# Install official Android build template if missing.
TEMPLATE_SRC="${GODOT_ANDROID_SOURCE:-$HOME/.local/share/godot/export_templates/4.3.stable/android_source.zip}"
# Godot looks for the stamp at android/.build_version (parent of the gradle build dir).
if [[ ! -f "$ROOT/android/.build_version" ]]; then
  echo "Installing Android build template..."
  mkdir -p "$ROOT/android/build"
  unzip -oq "$TEMPLATE_SRC" -d "$ROOT/android/build"
fi
printf '4.3.stable\n' > "$ROOT/android/.build_version"
touch "$ROOT/android/build/.gdignore"
# Keep compile/target SDK at 35 if the template still ships 34.
python3 - << 'PY2'
from pathlib import Path
p = Path("android/build/config.gradle")
if p.exists():
    t = p.read_text()
    t = t.replace("compileSdk         : 34,", "compileSdk         : 35,")
    t = t.replace("targetSdk          : 34,", "targetSdk          : 35,")
    p.write_text(t)
PY2

# Inject keystore paths/passwords into a temporary copy of the preset, then restore.
cp -a "$PRESET" "$BACKUP"
restore() {
  if [[ -f "$BACKUP" ]]; then
    mv -f "$BACKUP" "$PRESET"
  fi
}
trap restore EXIT

python3 - "$PRESET" "$STORE" "$PASSFILE" "$ALIAS" << 'PY'
import re, sys, pathlib
preset, store, passfile, alias = sys.argv[1:5]
pw = pathlib.Path(passfile).read_text(encoding="utf-8").strip()
# Escape for Godot cfg strings
def esc(s):
    return s.replace("\\", "\\\\").replace('"', '\\"')
t = pathlib.Path(preset).read_text()
def set_key(text, key, value):
    pat = re.compile(rf'(?m)^{re.escape(key)}=.*$')
    line = f'{key}="{esc(value)}"'
    if pat.search(text):
        return pat.sub(line, text, count=1)
    # insert after package/signed if present
    return text.replace("package/signed=true", "package/signed=true\n" + line, 1)
t = set_key(t, "keystore/release", store)
t = set_key(t, "keystore/release_user", alias)
t = set_key(t, "keystore/release_password", pw)
# also point debug at release? no — leave debug empty / default
pathlib.Path(preset).write_text(t)
print("Export presets patched for signing (passwords not printed).")
PY

export_one() {
  local format="$1" # 0 apk, 1 aab
  local dest="$2"
  python3 - "$PRESET" "$format" "$dest" << 'PY'
import re, sys, pathlib
preset, fmt, dest = sys.argv[1:4]
t = pathlib.Path(preset).read_text()
t = re.sub(r'(?m)^gradle_build/export_format=.*$', f'gradle_build/export_format={fmt}', t, count=1)
t = re.sub(r'(?m)^export_path=.*$', f'export_path="{dest}"', t, count=1)
pathlib.Path(preset).write_text(t)
PY
  echo "Exporting $dest (format=$format)..."
  "$GODOT" --headless --path "$ROOT" --export-release "Android" "$dest"
}

export_one 1 "$AAB"
export_one 0 "$APK"

echo "Release artifacts:"
ls -lh "$AAB" "$APK" 2>/dev/null || true
