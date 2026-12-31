#!/usr/bin/env bash
# Headless Godot Android APK export for GitHub Actions runners (Ubuntu).
# Downloads the official Godot editor + export templates (cached by the workflow),
# imports the project, exports the first preset in export_presets.cfg and verifies
# the APK signature. With Android signing secrets set, patches package/signed=true
# in the runner copy of export_presets.cfg only (never committed).
set -euo pipefail

WS="${GITHUB_WORKSPACE:-$(pwd)}"
cd "$WS"

GODOT_VERSION="${GODOT_VERSION:-4.8-stable}"
GODOT_MM="${GODOT_VERSION%-stable}"
TPL_VER="${GODOT_MM}.stable"
BASE_URL="https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}"
GODOT_DIR="$HOME/godot"
GODOT="$GODOT_DIR/Godot_v${GODOT_VERSION}_linux.x86_64"
TMP="${RUNNER_TEMP:-/tmp}"

mkdir -p "$GODOT_DIR" "$HOME/.android" "$HOME/.config/godot"
if [ ! -x "$GODOT" ]; then
  echo "Downloading Godot ${GODOT_VERSION}..."
  curl -fsSL "$BASE_URL/Godot_v${GODOT_VERSION}_linux.x86_64.zip" -o "$GODOT_DIR/godot.zip"
  unzip -q -o "$GODOT_DIR/godot.zip" -d "$GODOT_DIR"
  rm -f "$GODOT_DIR/godot.zip"
  chmod +x "$GODOT"
fi
"$GODOT" --version

TPL_DIR="$HOME/.local/share/godot/export_templates/${TPL_VER}"
if [ ! -f "$TPL_DIR/android_release.apk" ] || [ ! -f "$TPL_DIR/android_debug.apk" ]; then
  echo "Downloading Godot export templates..."
  rm -rf "$TPL_DIR"
  mkdir -p "$TPL_DIR"
  TPL_TMP="$(mktemp -d)"
  curl -fsSL "$BASE_URL/Godot_v${GODOT_VERSION}_export_templates.tpz" -o "$TPL_TMP/tpl.zip"
  unzip -q "$TPL_TMP/tpl.zip" -d "$TPL_TMP/x"
  mv "$TPL_TMP/x/templates/"* "$TPL_DIR/"
  rm -rf "$TPL_TMP"
fi

[ -f export_presets.cfg ] || { echo "::error::No export_presets.cfg found. Add an Android preset (see templates/godot-scaffold/export_presets.cfg in antigen-vsa/repo-template)."; exit 1; }
PRESET="${GODOT_EXPORT_PRESET:-$(python3 - <<'PY'
import re
s = open('export_presets.cfg').read()
m = re.search(r'\[preset\.0\][^\[]*?^name="([^"]+)"', s, re.M)
print(m.group(1) if m else 'Android')
PY
)}"
echo "Preset: $PRESET"

DBG_KS="$HOME/.android/debug.keystore"
if [ ! -f "$DBG_KS" ]; then
  keytool -keyalg RSA -genkeypair -alias androiddebugkey -keypass android \
    -keystore "$DBG_KS" -storepass android \
    -dname "CN=Android Debug,O=Android,C=US" -validity 9999 -deststoretype pkcs12 >/dev/null
fi

JAVA_SDK="${JAVA_HOME:-$(dirname "$(dirname "$(readlink -f "$(command -v java)")")")}"
ANDROID_SDK="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-/usr/local/lib/android/sdk}}"
cat > "$HOME/.config/godot/editor_settings-${GODOT_MM}.tres" <<EOF
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/android_sdk_path = "${ANDROID_SDK}"
export/android/java_sdk_path = "${JAVA_SDK}"
export/android/debug_keystore = "${DBG_KS}"
export/android/debug_keystore_user = "androiddebugkey"
export/android/debug_keystore_pass = "android"
EOF

SIGNING="debug"
RELEASE_KS=""
KEYSTORE_PATH="$DBG_KS"
KEYSTORE_USER="androiddebugkey"
KEYSTORE_PASS="android"
if [ -n "${ANDROID_KEYSTORE_BASE64:-}" ] && [ -n "${ANDROID_KEYSTORE_PASSWORD:-}" ] && [ -n "${ANDROID_KEY_ALIAS:-}" ]; then
  RELEASE_KS="$TMP/release.keystore"
  umask 077
  printf '%s' "$ANDROID_KEYSTORE_BASE64" | base64 -d > "$RELEASE_KS"
  chmod 600 "$RELEASE_KS"
  keytool -list -keystore "$RELEASE_KS" -storepass "$ANDROID_KEYSTORE_PASSWORD" -alias "$ANDROID_KEY_ALIAS" >/dev/null
  KEYSTORE_PATH="$RELEASE_KS"
  KEYSTORE_USER="$ANDROID_KEY_ALIAS"
  KEYSTORE_PASS="$ANDROID_KEYSTORE_PASSWORD"
  SIGNING="release"
  if [ -n "${ANDROID_KEY_PASSWORD:-}" ] && [ "$ANDROID_KEY_PASSWORD" != "$ANDROID_KEYSTORE_PASSWORD" ]; then
    echo "::warning::Godot needs the keystore password and key password to be the same; using ANDROID_KEYSTORE_PASSWORD."
  fi
fi
# package/signed=false produces an UNSIGNED APK (apksigner rejects it). Always sign:
# release secrets -> release keystore; otherwise the debug key as release keystore.
sed -i 's|^package/signed=.*|package/signed=true|' export_presets.cfg
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$KEYSTORE_PATH"
export GODOT_ANDROID_KEYSTORE_RELEASE_USER="$KEYSTORE_USER"
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$KEYSTORE_PASS"
export GODOT_ANDROID_KEYSTORE_DEBUG_PATH="$DBG_KS"
export GODOT_ANDROID_KEYSTORE_DEBUG_USER="androiddebugkey"
export GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD="android"

echo "Importing project..."
"$GODOT" --headless --path "$WS" --import > "$TMP/godot-import.log" 2>&1 || true
"$GODOT" --headless --path "$WS" --import > "$TMP/godot-import.log" 2>&1 || { tail -n 60 "$TMP/godot-import.log" || true; echo "::error::Godot import failed"; exit 1; }

APK="$WS/build/android/app-release.apk"
mkdir -p "$(dirname "$APK")"
rm -f "$APK"
echo "Exporting $PRESET -> $APK..."
set +e
"$GODOT" --headless --path "$WS" --export-release "$PRESET" "$APK" > "$TMP/godot-export.log" 2>&1
RC=$?
set -e
tail -n 30 "$TMP/godot-export.log" || true
if [ "$RC" -ne 0 ] || [ ! -s "$APK" ]; then
  echo "::error::Godot export failed (exit $RC)"
  grep -iE "error|failed|missing|invalid|incorrect" "$TMP/godot-export.log" | head -n 30 || true
  rm -f "$RELEASE_KS"
  exit 1
fi

unzip -t "$APK" > /dev/null
echo "ZIP integrity (unzip -t): OK"
APKSIGNER="$(ls -d "$ANDROID_SDK"/build-tools/*/apksigner | sort -V | tail -n 1)"
CERTS="$("$APKSIGNER" verify --print-certs "$APK")"
echo "$CERTS" | sed -n '1,3p'
if [ "$SIGNING" = "release" ] && echo "$CERTS" | grep -q "CN=Android Debug"; then
  echo "::error::Signing secrets are set, but the APK is still debug-signed."
  rm -f "$RELEASE_KS"
  exit 1
fi
if [ "$SIGNING" = "debug" ] && ! echo "$CERTS" | grep -q "CN=Android Debug"; then
  echo "::warning::Expected the debug key fallback signature, got a different certificate."
fi

{
  echo "### Release APK (Godot, informational; APK size is NOT a goal)"
  ls -lh "$APK"
  sha256sum "$APK"
  if [ "$SIGNING" = "release" ]; then
    echo "- Signing: release keystore from secrets"
  else
    echo "- Signing: debug key (set ANDROID_KEYSTORE_BASE64, ANDROID_KEYSTORE_PASSWORD, ANDROID_KEY_ALIAS and ANDROID_KEY_PASSWORD secrets for a release signature)"
  fi
} | tee -a "${GITHUB_STEP_SUMMARY:-/dev/null}"

rm -f "$RELEASE_KS" "$TMP/godot-import.log" "$TMP/godot-export.log"
