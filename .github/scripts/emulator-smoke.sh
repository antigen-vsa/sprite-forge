#!/usr/bin/env bash
# Runs inside android-emulator-runner after the emulator has booted.
# The APK artifact (download-artifact -> apk/) must be in the workspace.
set -euo pipefail

WS="${GITHUB_WORKSPACE:-$(pwd)}"
cd "$WS"

SDKDIR="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-/usr/local/lib/android/sdk}}"
ADB="$SDKDIR/platform-tools/adb"
[ -x "$ADB" ] || ADB="$(command -v adb)"
AAPT="$(ls -d "$SDKDIR"/build-tools/*/aapt2 2>/dev/null | sort -V | tail -n 1 || true)"
[ -n "$AAPT" ] && [ -x "$AAPT" ] || AAPT="$(command -v aapt2)"

APK="$(find "$WS/apk" -name '*.apk' -type f | head -n 1)"
[ -n "$APK" ] || { echo "::error::No APK artifact found"; exit 1; }
PKG="$("$AAPT" dump badging "$APK" | sed -n "s/^package: name='\([^']*\)'.*/\1/p")"
[ -n "$PKG" ] || { echo "::error::Could not read package name from APK"; exit 1; }
echo "APK: $APK ($(du -h "$APK" | cut -f1)) — package $PKG"

"$ADB" install -r "$APK"
"$ADB" logcat -c
"$ADB" shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1
sleep 15

mkdir -p "$WS/smoke"
"$ADB" exec-out screencap -p > "$WS/smoke/launch.png" || true
"$ADB" logcat -d -b crash > "$WS/smoke/crash.log" || true
"$ADB" logcat -d '*:E' | tail -n 200 > "$WS/smoke/logcat-errors.log" || true

PID="$("$ADB" shell pidof "$PKG" | tr -d '\r' || true)"
if [ -z "$PID" ]; then
  echo "::error::$PKG is not running 15s after launch (crash or ANR?)"
  cat "$WS/smoke/crash.log" || true
  exit 1
fi
if grep -qE "FATAL EXCEPTION|ANR in|$PKG" "$WS/smoke/crash.log"; then
  echo "::error::Crash buffer reported a failure for $PKG"
  cat "$WS/smoke/crash.log"
  exit 1
fi

{
  echo "### Emulator smoke test"
  echo "- APK: \`$APK\`"
  echo "- Package: \`$PKG\`"
  echo "- Process alive after 15s: pid $PID"
  echo "- Crash buffer clean"
} | tee -a "${GITHUB_STEP_SUMMARY:-/dev/null}"
