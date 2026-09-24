# Notification implementation plan

Analysis of where local notifications must be implemented in Lesson Loom.

> **Status:** Phase 1 is implemented (see `lib/services/notification/` and the
> tests in `test/`). This document is kept as the design record; sections
> below were corrected where the original analysis turned out to be wrong
> (notably: the plugin does **not** auto-merge its receivers — see section 2).

## 1. Current state

What already exists:

- `lib/models/weave.dart` — `WeaveNotification` (id, `hour`, `minute`, `message`,
  `questions`, `timeString`, `timeOfDayMinutes`) and `Schedule` (`occursOn`,
  `firstOccurrence`). All the data needed to compute *when* a notification fires.
- `lib/services/weave_store.dart` — the single owner of weave lifecycle
  mutations: `importWeaveDraft`, `saveWeave`, `startWeave`, `pauseWeave`,
  `resumeWeave`, `finishWeave`, `archiveWeave`, `restoreWeave`, `deleteWeave`.
  Every notification-affecting action in the UI funnels through one of these
  methods.

What is missing:

- No notification plugin in `pubspec.yaml`.
- No `POST_NOTIFICATIONS` permission in
  `android/app/src/main/AndroidManifest.xml`.
- No code that schedules, cancels, shows, or handles taps of notifications.
- No permission-request flow.

## 2. Plugin choice

`flutter_local_notifications` (local notifications only; no FCM, matching the
privacy requirements).

- Scheduling mode: `AndroidScheduleMode.inexactAllowWhileIdle` — best-effort,
  no exact-alarm access, per the README's technical direction.
- Times are "device local time" (README: an `08:00` notification stays at
  local 08:00): use `zonedSchedule` with the device's current timezone
  (`timezone.TzDatabase.local.name`, transitively provided by the plugin).
- **The app must declare the plugin receivers in its own
  `AndroidManifest.xml`.** The plugin's manifest contains only the
  permission; without the receiver declaration the alarm fires but no
  notification is ever posted (verified on the emulator via `dumpsys
  notification`). Required declarations:

  ```xml
  <receiver
      android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver"
      android:exported="false" />
  <receiver
      android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver"
      android:exported="false">
    <intent-filter>
      <action android:name="android.intent.action.BOOT_COMPLETED"/>
      <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>
    </intent-filter>
  </receiver>
  ```

## 3. Key technical constraint

Android local notifications are **one-shot**; there is no OS-level
recurrence. A daily thread therefore needs **one scheduled notification per
active day**:

- Finite schedule (`after_days`): schedule all remaining days when the weave
  starts (bounded by `end.days`).
- `once`: one day only.
- Indefinite (`never`): schedule a rolling window (suggested: 14 days) and
  resync whenever the app starts or resumes.

Resync must also **skip times already past today** (weave started at 15:00
must not fire today's 08:00 notification) and **never fire before the weave
start date** (future starts simply schedule dates in the future).

## 4. New files

All under `lib/services/notification/`, per the README rule that scheduling
and notifications live in named subdirectories under `services`.

### 4.1 `notification_service.dart` — platform boundary

```dart
abstract class NotificationService {
  Future<void> initialize({required void Function(NotificationTap) onTapped});
  Future<bool> hasPermission();
  Future<bool> requestPermission();
  Future<void> schedule(int id, {required DateTime when, required String title,
                        required String body, required String payload});
  Future<void> cancel(int id);
}
```

The service does not allocate ids: the registry hands out a stable platform
id (monotonic, persisted, never reused) and the scheduler passes it in, so
re-scheduling a key replaces the existing alarm instead of stacking a new
one. There is no `cancelAllForWeave` on the service — the scheduler derives
the per-weave id list from the registry and cancels them individually, which
keeps the service a thin, id-level boundary.

**Cancelling one weave (feedback 4):** the registry key is namespaced by
weave — `weaveId|threadId|notificationId|dateKey|timeString` — so
`cancelWeave(weaveId)` is exact: cancel every registry entry whose key starts
with `weaveId|`, call `service.cancel` per entry, and drop them from the
registry. No other weave's entries are touched.

- `LocalNotificationService` — real implementation on
  `FlutterLocalNotificationsPlugin`; creates one notification channel
  ("Reminders"), `inexactAllowWhileIdle` scheduling, payload = JSON string
  `{weaveId, threadId, notificationId}`.
- `FakeNotificationService` (in `test/` or exported for tests) — records
  schedule/cancel calls; makes the whole sync logic unit-testable without a
  device.

### 4.2 `notification_scheduler.dart` — pure scheduling logic

**Authoritative resync / self-healing (feedback 5).** Resync does not merely
add missing keys: on every resync it re-issues `service.schedule` for *all*
surviving desired keys, using the same platform id from the registry
(re-scheduling with the same id replaces the OS alarm). This makes the
registry the source of truth and self-heals the main desync direction —
registry says "scheduled" but the OS alarm was lost (OS bug, battery
optimization, clock change) — on the next app start/resume/lifecycle change.
Cost is a few dozen AlarmManager writes, negligible.

The opposite direction (alarm exists, registry gone — only possible after an
app data wipe) is harmless in practice: the weave data is wiped with the
registry, the tap handler validates payloads against the store and ignores
unknown ones, and a reinstall clears all alarms. Documented as a known edge
case, not engineered against.

**Why no daily background job (feedback 6).** A WorkManager/AlarmManager job
would carry the same Doze/best-effort limitations as the notifications it is
maintaining, and needs a second plugin for a single periodic call. The
14-day rolling window means an indefinite weave only needs the app opened
once every 14 days to extend its horizon — acceptable for a practice app, and
it keeps us on the inexact path the README's technical direction requires
(no exact-alarm access).

The core algorithm, **pure Dart** (injectable `DateTime now` / clock so tests
are deterministic):

```
desired(weave, now):
  if weave.status != active or startDate == null: return []
  for thread in weave.threads:
    days = dates in [max(today, firstOccurrence), endOfSchedule]
           where thread.schedule.occursOn(startDate, date),
           window-capped for indefinite schedules
    for date in days:
      for n in thread.notifications:
        when = date.at(n.hour, n.minute)
        if when > now:
          yield key: '${weave.id}|${thread.id}|${n.id}|${dateKey(date)}|${n.timeString}'
                when, title: weave.title (or thread.title), body: n.message,
                payload: {weaveId, threadId, notificationId}
```

`NotificationScheduler.resyncWeave(weave)` diffs `desired` against the
persisted registry:

- keys in registry but not desired → `service.cancel(platformId)`;
- keys in desired but not registry → `service.schedule(...)` and record the
  platform id;
- keys whose `when` changed (time is part of the key, so a time edit
  naturally produces a cancel + reschedule) → handled by the same two cases.

`resyncAll(weaves)` = `resyncWeave` for every active weave; used at app start
and on resume.

Because the key contains the time, editing a notification time, deleting a
thread, or moving the schedule always produces the correct diff without any
special cases.

### 4.3 `notification_registry.dart`

Persists `Map<String, int>` (logical key → Android notification id) in
`SharedPreferences` (the store already uses prefs), e.g. under
`lesson_loom.notifications`. Platform ids are allocated as incrementing
integers. The registry is what makes resync a cheap diff instead of
cancel-all/schedule-all, and what makes `cancelWeave` a key-prefix lookup.

## 5. Modified files — exact hook points

### 5.1 `pubspec.yaml`

Add `flutter_local_notifications` (which brings `timezone`).

### 5.2 `android/app/src/main/AndroidManifest.xml`

```xml
<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
```

Runtime permission on API 33+; the plugin's request API covers it.

### 5.3 `lib/services/weave_store.dart` — the central wiring point

Give the store an **optional** `NotificationScheduler` (constructor
parameter; `WeaveStore.fromPreferences` keeps working unchanged, so all
existing unit tests stay green). Fire-and-forget calls from the mutations —
the store stays synchronous:

| Method                     | Notification action                          |
| -------------------------- | -------------------------------------------- |
| `startWeave`               | `resyncWeave(updated)` (future dates included; nothing fires early) |
| `saveWeave`                | `resyncWeave(weave)` when `status == active` |
| `resumeWeave`              | `resyncWeave(updated)`                       |
| `pauseWeave`               | `cancelWeave(id)`                            |
| `finishWeave`              | `cancelWeave(id)`                            |
| `archiveWeave`             | `cancelWeave(id)`                            |
| `restoreWeave`             | no-op (already cancelled; defensively cancel)|
| `deleteWeave`              | `cancelWeave(id)` + drop registry entries    |
| `importWeaveDraft`         | no-op (drafts send nothing)                  |

Injecting into the store (rather than calling a sync service from each of the
~8 UI call sites in `weaves_page.dart`, `weave_detail_page.dart`,
`archived_weaves_page.dart`, and the start dialog) guarantees no mutation
path can forget to update notifications.

### 5.4 `lib/main.dart` — initialization, launch tap, startup resync

`main()` **must stay synchronous** (the integration-test helper re-invokes
it in-process), so the plugin is initialized in the app's existing async
load path:

- `LessonLoomApp`'s `WeaveStore.create().then(...)` also initializes
  `LocalNotificationService` (channel + tap callback) and runs
  `scheduler.resyncAll(store.listWeaves())` once ready.
- Tap handling: register `onDidReceiveNotificationResponse`; on cold start
  also call `getNotificationAppLaunchDetails` and hand any pending
  `{weaveId, threadId}` target to the `AppShell` so it can navigate after
  the first frame.
- Wrap the root widget in a `WidgetsBindingObserver`; on
  `AppLifecycleState.resumed` run `resyncAll` — this extends the rolling
  window for indefinite schedules and re-anchors local times after travel
  (best-effort, matching the README's battery-savings caveat).

### 5.5 `lib/app_shell.dart` — tap navigation

Receive the pending/foreground tap target (callback or a small controller
object) and navigate: select the Weaves destination and open the weave's
detail view for `weaveId`. v1 opens the weave detail (which shows the thread
and its questions); deep-linking straight to a single question is a
follow-up.

### 5.6 `lib/pages/weaves_page.dart` + `lib/pages/weave_detail_page.dart` — permission

The README requires a **contextual permission request when the user
activates their first weave**, in exactly two places:

- `_StartWeaveDialogState` confirm button (weaves_page.dart)
- `_WeaveDetailPageState._startWeave` (weave_detail_page.dart)

Both: if the weave being started is the first active one and
`!service.hasPermission()`, call `service.requestPermission()` before /
independently of `store.startWeave(...)`. A denial must **not** block
activation (README), optionally followed by a neutral note pointing at
Settings. `restoreWeave` → draft and re-start goes through the same paths.

### 5.7 Debug hook (for the manual verification matrix)

A `kDebugMode`-gated "Send test notification" (e.g. in the Weaves detail for
a started weave, or a hidden action) that calls `service.schedule(now + 10s)`.
This is what lets the emulator smoke test and the manual matrix verify real
delivery without waiting for a scheduled time.

### 5.8 Asserting delivery from inside the test

`FlutterLocalNotificationsPlugin.getActiveNotifications()` (cross-platform in
v22) returns the notifications this app currently has active, with `id`,
`title`, `body`, and `payload`. The integration test polls it after
scheduling a uniquely-titled notification until the title appears (timeout
~90 s), then cancels and asserts it is gone — real emulator delivery is
asserted without any custom MainActivity channel.

Permission for the test: the system runtime-permission dialog cannot be
clicked from inside an integration test, so the runner pre-grants it before
launching the test:

```sh
adb shell pm grant com.cabbagemees.lesson_loom android.permission.POST_NOTIFICATIONS
```

The test asserts `hasPermission()` is true (failing with a clear message if
the grant step was skipped).

## 6. Verification plan

### Unit tests (`test/`)

`test/notification_scheduler_test.dart` with `FakeNotificationService` and a
fixed clock:

- finite daily weave: exactly the remaining days × notifications scheduled;
  past times today excluded; nothing before the start date;
- `once` thread: single notification;
- indefinite weave: window-capped (14 days);
- pause/finish/archive/delete → cancels; resume/start → reschedules;
- editing a notification time → old id cancelled, new id scheduled;
- resync is idempotent (no duplicate scheduling on second run);
- permission denial does not affect store state.

Existing `test/weave_store_test.dart` must keep passing unchanged
(scheduler is optional).

### Integration test (`integration_test/notifications_test.dart`, emulator)

Written **first** and driven green before any scheduler implementation
(feedback 8) — it proves the environment (plugin, manifest permission,
emulator delivery, observation channel) is correct:

1. Runner pre-grants `POST_NOTIFICATIONS` (see 5.8); the test asserts
   `hasPermission()`.
2. Initialize the plugin (channel + icon) exactly as the implementation will.
3. Schedule a uniquely-titled test notification ~10 s in the future via the
   same `zonedSchedule` path the implementation will use.
4. Poll `getActiveNotifications()` (5.8) up to ~90 s until the title appears
   — this asserts *real* delivery on the emulator.
5. Cancel it and assert it is no longer active.

After the implementation exists, the suite is extended:

- start a weave whose notification time is ~30 s ahead → delivered; tap (via
  `adb shell input` or manual step) opens the weave detail;
- pause the weave → the pending entry no longer fires;
- the permission-request API is exercised for its granted/denied return
  values (the system dialog itself stays in the manual matrix).

### Manual matrix (one-time, documented in the README test notes)

- permission granted / denied / revoked in Settings;
- foreground, background, process killed (notifications survive — they live
  in AlarmManager);
- device reboot (plugin boot receiver reschedules);
- timezone change (time re-anchored on next app launch);
- multiple notifications on one day fire in time order;
- tap opens the correct weave.

## 7. Implementation order (test-first per feedback 8)

0. **Integration test green first, no implementation yet:** add the plugin,
   the manifest permission and receiver declarations (sections 2 and 5.2),
   and `integration_test/notifications_test.dart` (the five steps above).
   Run it on the emulator until it passes — at this point it schedules the
   test notification with a few direct plugin calls, no scheduler code.
1. `NotificationService` (real + fake), registry, and the pure-Dart
   `NotificationScheduler`, with the unit tests from section 6.
2. Wire the scheduler into `WeaveStore` mutations; startup resync in
   `main.dart`; lifecycle-resumed resync; authoritative re-schedule.
3. Permission flow at the two activation points; tap navigation in
   `AppShell` (README: opening a notification goes to its thread/question).
4. Debug "send test notification" hook; extend the integration test to the
   full lifecycle matrix; manual matrix run.

## 8. Known limitations (already consistent with the README)

- Inexact scheduling: delivery may be delayed under battery-saving modes.
- Indefinite schedules depend on the app being launched at least once within
  the rolling window to extend future days.
- Timezone travel is re-anchored only when the app next launches/resumes.
- Notification content shown on the lock screen is the authored message
  (no reflection content, per privacy rules).
