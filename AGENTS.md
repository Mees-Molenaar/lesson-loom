# Agent instructions

## Design system

Before creating or changing UI, read [the Lesson Loom design system](docs/design-system/README.md).
It defines the app's visual direction, component contracts, voice, accessibility targets,
and current-to-target adoption guidance. Use [tokens.json](docs/design-system/tokens.json)
for exact target values and [preview.html](docs/design-system/preview.html) for visual examples.
The preview is a design reference, not a claim that those screens are implemented.
Reuse `lib/theme/` and `lib/widgets/loom/`; do not introduce page-local palettes or a parallel UI kit.
Product behavior remains defined by the root README. Preserve the app's private,
nonjudgmental character: no streaks, scores, or punitive unanswered-question states.

## Required Dart checks

After changing Dart code, always format all application and test sources and run the analyzer before finishing:

```sh
dart format lib test integration_test
flutter analyze
```

Include any new Dart source directories in the format command. Do not consider a Dart change complete until both commands succeed.

## Running Flutter integration tests on Android

These integration tests run directly on an Android emulator with Flutter; no separate Android instrumentation runner is required.

1. List the available emulators:

   ```sh
   flutter emulators
   ```

2. Launch an Android emulator (this repository was verified with the configured Pixel API 34 emulator):

   ```sh
   flutter emulators --launch Pixel_3a_API_34_extension_level_7_arm64-v8a
   ```

3. Wait until Android has finished booting:

   ```sh
   adb wait-for-device
   while [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" != "1" ]; do sleep 2; done
   ```

4. Get the emulator's device ID:

   ```sh
   flutter devices
   ```

   The ID is typically `emulator-5554`, but use the value reported by `flutter devices`.

5. Grant the notification permission, then run. Starting a Weave requires
   `POST_NOTIFICATIONS` on Android 14, and the test runner (re)installs the
   app, which wipes any earlier grant. On a headless emulator nobody can
   answer the runtime permission dialog, so an ungranted run leaves the
   dialog pending and every Weave-starting test fails. Install the app,
   grant the permission, then run the tests:

   ```sh
   flutter build apk --debug
   adb install -r build/app/outputs/flutter-apk/app-debug.apk
   adb shell pm grant com.cabbagemees.lesson_loom android.permission.POST_NOTIFICATIONS
   ```

   The runner also uninstalls the app when a run finishes, so repeat the
   grant before each run.

6. Run an integration-test file on that device:

   ```sh
   flutter test integration_test/home_test.dart -d emulator-5554
   ```

   Replace the device ID as needed. Run the other suites the same way:

   ```sh
   flutter test integration_test/weaves_test.dart -d emulator-5554
   flutter test integration_test/history_test.dart -d emulator-5554
   ```

Flutter builds and installs the debug APK before executing the tests. On a new Android SDK installation, the first run can take longer while the required build tools are installed.

## Current test status

The Android test harness is working: the tests build, install, and execute on the emulator, and the home, Weaves, and history integration suites pass. Each test clears SharedPreferences in `setUp` and `tearDown`, so every test starts from an empty store; an interrupted run leaves at most the data of the single in-flight test.
