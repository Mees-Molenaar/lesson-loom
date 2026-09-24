#!/bin/bash
#
# Runs the Android notification integration test on the emulator:
#   1. Build the debug APK (includes the POST_NOTIFICATIONS manifest entry).
#   2. Install it on the emulator.
#   3. Pre-grant the runtime permission (the test cannot click the system
#      permission dialog itself).
#   4. Verify the grant took effect, then run the integration test.
#
# Usage:
#   ./scripts/run_notifications_integration_test.sh [device-id]
#
# The default device id is emulator-5554; run `flutter devices` to list
# connected devices and pass a different id if needed.

set -euo pipefail

PACKAGE="com.cabbagemees.lesson_loom"
DEVICE="${1:-emulator-5554}"
TEST_FILE="integration_test/notifications_test.dart"

# Wait for the emulator to finish booting (no-op if it is already up).
adb wait-for-device
while [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" != "1" ]; do
  echo "Waiting for $DEVICE to finish booting..."
  sleep 2
done

echo "==> Building debug APK"
flutter build apk --debug

echo "==> Installing on $DEVICE"
flutter install --debug -d "$DEVICE"

echo "==> Granting POST_NOTIFICATIONS"
adb -s "$DEVICE" shell pm grant "$PACKAGE" android.permission.POST_NOTIFICATIONS

# Verify the grant actually took effect. Failing here gives a much better
# error than letting the integration test fail after a long build/install.
GRANTED="$(adb -s "$DEVICE" shell dumpsys package "$PACKAGE" | grep 'android.permission.POST_NOTIFICATIONS' | grep -c 'granted=true' || true)"
if [ "$GRANTED" -eq 0 ]; then
  echo "ERROR: POST_NOTIFICATIONS grant did not take effect on $DEVICE." >&2
  echo "Check that the package is installed and declares the permission." >&2
  exit 1
fi

echo "==> Running integration test"
# Keep the screen on for the duration of the test so the device cannot
# enter Doze and batch the inexact alarm past the delivery window.
adb -s "$DEVICE" shell svc power stayon true
trap 'adb -s "$DEVICE" shell svc power stayon false' EXIT

flutter test "$TEST_FILE" -d "$DEVICE"
