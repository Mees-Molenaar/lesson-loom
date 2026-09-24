package com.cabbagemees.lesson_loom

import android.app.Notification
import android.app.NotificationManager
import android.content.Context
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
  private val timezoneChannel = "lesson_oom/timezone"
  private val notificationsDebugChannel = "lesson_oom/notifications_debug"

  override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
    super.configureFlutterEngine(flutterEngine)

    // The timezone plugin (package:timezone) needs the device's IANA
    // zone name to build TZDateTime values anchored to local device time.
    MethodChannel(flutterEngine.dartExecutor.binaryMessenger, timezoneChannel)
      .setMethodCallHandler { call, result ->
        when (call.method) {
          "getLocalTimezone" ->
            // Returns the IANA zone name, e.g. "Europe/Amsterdam".
            result.success(java.util.TimeZone.getDefault().getID())
          else -> result.notImplemented()
        }
      }

    // Debug-only observation channel: lets integration tests read the titles
    // of this app's currently active (delivered, not yet dismissed)
    // notifications, because neither the notification plugin nor the app
    // otherwise exposes delivered notifications back to Dart.
    if (!BuildConfig.DEBUG) return
    MethodChannel(flutterEngine.dartExecutor.binaryMessenger, notificationsDebugChannel)
      .setMethodCallHandler { call, result ->
        when (call.method) {
          "getActiveTitles" -> {
            val manager =
              getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val titles =
              manager.activeNotifications.mapNotNull { statusBar ->
                statusBar.notification.extras
                  .getCharSequence(Notification.EXTRA_TITLE)
                  ?.toString()
              }
            result.success(titles)
          }
          else -> result.notImplemented()
        }
      }
  }
}
