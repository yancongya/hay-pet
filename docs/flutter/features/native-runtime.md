# Native Runtime Contract

## Scope

This contract covers device-local lesson scheduling, background audio,
countdown presentation, biometric app lock, and build-time native validation.
These preferences are intentionally local and are not synchronized through the
Hay!Pet account API.

## References

- Hay!Pet Web behavior: `frontend/src/views/OnlineLessonsView.vue`
- Flutter lesson UI: `flutter/lib/screens/online_lessons/online_lessons_screen.dart`
- BeeCount app lock: `reference/BeeCount/lib/services/security/app_lock_service.dart`
- BeeCount app lock settings: `reference/BeeCount/lib/pages/settings/app_lock_settings_page.dart`

## Runtime Contract

- Android uses `android_alarm_manager_plus` with an exact, wakeup,
  allow-while-idle, reboot-rescheduled one-shot alarm.
- The alarm and foreground UI share `LessonScheduleStore`; the persisted plan
  includes time, audio identity/URL, loop count, and stop timer.
- Background playback stops after the configured loop count or deadline and
  stores a local execution result.
- Non-Android platforms use an in-process timer while the app remains alive.
- iOS declares background audio capability, but iOS does not guarantee that an
  app can launch arbitrary playback at a scheduled time. User-visible
  notification scheduling remains a native follow-up.
- App lock is enabled only after successful biometric authentication. It
  supports immediate, 1-minute, 5-minute, and 15-minute resume timeouts.
- App-lock and lesson-schedule preferences remain device-local.

## Automated Validation

- `lesson_schedule_store_test.dart`: persistence, bounds, expiration, cleanup.
- `lesson_schedule_countdown_test.dart`: elapsed and no-plan presentation.
- `app_lock_service_test.dart`: availability, authentication, timeout, UI.
- `settings_navigation_test.dart`: settings entry presence.
- `flutter analyze` and full `flutter test`.
- `flutter build apk --debug` validates Android plugin, manifest, Kotlin, and
  Gradle integration without a phone.
- `flutter build ios --simulator --debug` requires full Xcode and CocoaPods.

## Physical-device Acceptance

- Exact alarm permission behavior on Android 12+.
- Playback after process death, reboot, Doze, and vendor power management.
- Audio focus during calls, alarms, Bluetooth changes, and headset removal.
- Face ID/fingerprint system UI and cancellation behavior.
- Long-duration playback, power consumption, and Drift synchronization.
