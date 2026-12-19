#!/usr/bin/env bash
# Zenda emulator checks (run by .github/workflows/android.yml inside the
# Android emulator runner, from the repository root).
#   $1 = x86_64 release APK (debug-key signed)   $2 = output folder
set -u -o pipefail
APK="$1"; OUT="$2"; PKG=com.arasworks.zenda
mkdir -p "$OUT"
FAIL=0
fail() { echo "❌ $*" | tee -a "$OUT/result.txt"; FAIL=1; }
ok() { echo "✅ $*" | tee -a "$OUT/result.txt"; }
shot() { adb exec-out screencap -p > "$OUT/$1.png" 2>/dev/null || true; }

adb wait-for-device
adb shell settings put system screen_off_timeout 1800000 || true
adb uninstall $PKG >/dev/null 2>&1 || true

# 1. Install the release build and check permissions.
adb install -r "$APK" || { fail "install failed"; exit 1; }
adb shell dumpsys package $PKG > "$OUT/dumpsys-package.txt"
if grep -E 'android\.permission\.(INTERNET|ACCESS_NETWORK_STATE|ACCESS_WIFI_STATE|CHANGE_NETWORK_STATE)' "$OUT/dumpsys-package.txt"; then
  fail "release APK asks for a network permission"
else
  ok "no network permission in the release APK"
fi

# 2. First launch of the release build: no crash, no sign-in.
adb logcat -c
adb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null
sleep 35
shot 01-ilk-acilis
if adb shell pidof $PKG >/dev/null; then ok "release app is running after first launch"; else fail "release app is not running"; fi
adb logcat -d > "$OUT/logcat-release-1.txt"
if grep -E "FATAL EXCEPTION|Fatal signal" "$OUT/logcat-release-1.txt"; then fail "crash on first launch"; fi
# a socket attempt without INTERNET permission fails with EACCES/"Permission denied"
grep -iE "socket.*(permission denied|EACCES)|SocketException" "$OUT/logcat-release-1.txt" > "$OUT/network-attempts.txt" || true
if [ -s "$OUT/network-attempts.txt" ]; then echo "⚠️ network attempts in log (blocked):"; cat "$OUT/network-attempts.txt"; else ok "no network attempts in the log"; fi
adb shell am force-stop $PKG
sleep 2

# 3. Integration tests (debug build of the same code, same data).
cd frontend/appflowy_flutter
DEVICE=$(adb devices | awk 'NR==2{print $1}')
export ORG_GRADLE_PROJECT_zendaAbi=x86_64
export ZENDA_SHOTS="$OUT"
# flutter drive with --keep-app-running: unlike "flutter test" it does not
# uninstall the app afterwards, so run 2 really reopens the data of run 1.
drive() {
  flutter drive --driver=test_driver/integration_test.dart --target="$1" \
    -d "$DEVICE" --keep-app-running
}
if drive integration_test/zenda/zenda_1_first_run_test.dart 2>&1 | tee "$OUT/test-1.txt"; then
  ok "run 1: no sign-in, sample workspace, redesigned screens, note, trash, workspaces, icon"
else
  fail "run 1 failed"
fi
grep -qE "Test failed|Some tests failed|Failure Details|[1-9][0-9]* failed" "$OUT/test-1.txt" && fail "run 1 reported failures"
adb shell am force-stop $PKG
sleep 3
if drive integration_test/zenda/zenda_2_after_restart_test.dart 2>&1 | tee "$OUT/test-2.txt"; then
  ok "run 2: after a restart the note, workspaces, icon, trash and language are still there"
else
  fail "run 2 failed"
fi
grep -qE "Test failed|Some tests failed|Failure Details|[1-9][0-9]* failed" "$OUT/test-2.txt" && fail "run 2 reported failures"
cd - >/dev/null

# 4. Back to the release build on top of the same data, screenshots.
adb shell am force-stop $PKG
adb install -r "$APK" >/dev/null || fail "reinstall failed"
adb logcat -c
adb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null
sleep 25
shot 02-yeniden-acilis
adb logcat -d > "$OUT/logcat-release-2.txt"
if adb shell pidof $PKG >/dev/null; then ok "release app opens existing data"; else fail "release app not running on existing data"; fi

echo "----"; cat "$OUT/result.txt"
exit $FAIL
