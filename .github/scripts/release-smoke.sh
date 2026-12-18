#!/usr/bin/env bash
# Install the signed release APK on the emulator and check that it starts.
set -u
APK="$1"; PKG=com.joycros.zenda
adb wait-for-device
OUT=$(adb install -r "$APK" 2>&1); echo "$OUT"
if echo "$OUT" | grep -q "NO_MATCHING_ABIS"; then
  echo "this emulator image can't run arm64 apps; smoke test skipped"; exit 0
fi
echo "$OUT" | grep -q "Success" || { echo "install failed"; exit 1; }
adb logcat -c
adb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null
sleep 45
adb logcat -d > smoke-logcat.txt
if grep -E "FATAL EXCEPTION|Fatal signal" smoke-logcat.txt; then echo "crash"; exit 1; fi
adb shell pidof $PKG || { echo "app is not running"; grep -i zenda smoke-logcat.txt | tail -50; exit 1; }
echo "signed APK installs and starts"
