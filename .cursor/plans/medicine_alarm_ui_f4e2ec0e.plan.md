---
name: Medicine alarm UI
overview: Extend the existing Drift-backed reminder orchestrator with the `alarm` 5.x native runtime (looping sound, vibration, full-screen Flutter ring UI) and a per-medicine photo stored only in app-private storage. Keep meal/interval planning, profile scoping, and confirmation gates as they are.
todos:
  - id: alarm-port
    content: Add alarm 5.15, MedicineAlarmRuntime, bundled ringtone, init in main; stop dose audio on NotificationScheduler
    status: pending
  - id: stable-schedule
    content: Deterministic occurrence ids; orchestrator and deleter schedule/cancel via Alarm.set/stop and upsert pending reminder_events
    status: pending
  - id: permissions
    content: Drop USE_EXACT_ALARM; keep SCHEDULE_EXACT_ALARM prompt; add USE_FULL_SCREEN_INTENT and MainActivity RING/lock-screen flags; surface schedule failures
    status: pending
  - id: ringing-ui
    content: MedicineRingingScreen + /ringing route exempt from profile redirects; Taken, Snooze, Dismiss with adherence repository
    status: pending
  - id: reconcile
    content: On Alarm.init and timezone/resume, reconcile Drift planner output with native alarms; handle AlarmMoved/AlarmDropped
    status: pending
  - id: medicine-photo
    content: Schema v3 imagePath, encrypted app-private MedicineImageStore, upload on review card and medicine list
    status: pending
  - id: tests
    content: Unit tests for ids, scheduling, actions, profile isolation, reconcile, and image persistence
    status: pending
isProject: false
---

# Reliable medicine alarm (Android first)

## What already exists (do not replace)

- Planning stays in [`ReminderSchedulePlanner`](lib/features/reminders/domain/reminder_schedule_planner.dart) (meal and interval courses). [`MedicineReminderOrchestrator`](lib/features/reminders/application/medicine_reminder_orchestrator.dart) already expands future fire times (cap 128), writes `reminder_events`, and calls [`NotificationScheduler`](lib/features/reminders/data/notification_scheduler.dart).
- Confirm-only scheduling is already gated: [`PrescriptionReviewSubmitter`](lib/features/prescription/domain/prescription_review_submitter.dart) saves `confirmedByUser` rows, then `scheduleMedicine`. Deletes go through [`MedicineReminderDeleter`](lib/features/medicines/application/medicine_reminder_deleter.dart). Meal edits call `rescheduleAllForUser`.
- Drift lives in app documents (`medicine_reminder.db` from [`main.dart`](lib/main.dart)). Tables: `users`, `prescriptions`, `medicines` (no photo column), `reminder_events` (`status` free text, today only `'pending'`), `adherence_entries` (schema only — no repository). Status files [`adherence_status.dart`](lib/features/reminders/domain/adherence_status.dart) and [`reminder_event_status.dart`](lib/features/reminders/domain/reminder_event_status.dart) are empty.
- Event ids are **random UUIDs**, so a reschedule cannot replace the same occurrence. [`ReminderNotificationIds`](lib/features/reminders/domain/reminder_event_id.dart) hashes `userId + eventId` to a 31-bit int.
- [`NotificationScheduler.schedule`](lib/features/reminders/data/notification_scheduler.dart) uses `flutter_local_notifications` with **alarm sound and vibration**. Running that beside `alarm` would double-ring. Exact-alarm helpers (`canScheduleExactNotifications` / `requestExactAlarmsPermission`) and `POST_NOTIFICATIONS` already exist. Manifest already declares `SCHEDULE_EXACT_ALARM`, `USE_EXACT_ALARM`, `VIBRATE`, `RECEIVE_BOOT_COMPLETED`, plus the plugin’s `ScheduledNotificationBootReceiver`. [`BootReceiver.kt`](android/app/src/main/kotlin/com/medicinereminder/medicine_remainder_app/BootReceiver.kt) is empty and **not registered**.
- Router redirects in [`router.dart`](lib/app/router.dart) send users to the active profile home. An alarm must not follow the active profile.
- Prescription images are encrypted under app documents ([`PrescriptionImageStore`](lib/features/prescription/data/prescription_image_store.dart)). Medicines have no image. Review cards are [`MedicineReviewRowCard`](lib/features/prescription/presentation/medicine_review_row_card.dart).

Target package: **`alarm` 5.15.x** (current stable). Initialize with `Alarm.init()` in `main` after the existing timezone setup. Do not copy pre-5.0 samples. Wrap the static API behind a small `MedicineAlarmRuntime` so tests never touch the plugin.

```mermaid
flowchart LR
  confirm[Confirmed medicine]
  planner[ReminderSchedulePlanner]
  orch[MedicineReminderOrchestrator]
  db[(reminder_events)]
  alarmPkg[alarm package]
  ui[MedicineRingingScreen]
  confirm --> planner --> orch
  orch --> db
  orch --> alarmPkg
  alarmPkg --> ui
  ui --> db
```

## Alarm runtime (replaces dose audio, not the planner)

- `MedicineReminderOrchestrator.scheduleMedicine` keeps calling `ReminderSchedulePlanner.expand`. It stops calling `NotificationScheduler.schedule` for doses.
- Each future occurrence gets a **deterministic** id, for example UUID v5 of `userId|medicineId|local fire instant` (second precision). Alarm `id` is the existing 31-bit hash of that id (never 0). `Alarm.set` with the same id **replaces** the previous alarm.
- Upsert pending rows. On edit, meal-profile change, delete, or profile delete: `Alarm.stop` only **pending/snoozed** occurrences, then delete those rows. Do not delete `taken` / `dismissed` rows (adherence FKs cascade if the event row disappears).
- Payload is a short JSON string on `AlarmSettings.payload`: `userId`, `medicineId`, `reminderEventId`, `scheduledAt`. No diagnosis, prescription text, or full medicine record.
- Settings: `loopAudio: true`, `vibrate: true`, `androidFullScreenIntent: true`, `androidSnoozeDuration: 5 minutes`, `allowSameSecondScheduling: true` (several medicines can share a clock time), `allowAlarmOverlap: false` (ring one after another). `volumeEnforced: false` and no permanent volume write; omit a forced level so the alarm stream stays the user’s, and rely on the package to restore any temporary fade.
- Notification title/body: medicine name and dose/meal context only (`stopButton` + `androidSnoozeButton`). One alarm channel owned by the package. Do not add a second sounding channel.
- `NotificationScheduler` stays for **permission prompts** only (`POST_NOTIFICATIONS` and exact-alarm settings). Surface three outcomes to the confirm/list UI: scheduled, exact-alarm permission missing (open system settings, do not claim success), or `Alarm.set` failed.
- **Remove `USE_EXACT_ALARM`** from [`AndroidManifest.xml`](android/app/src/main/AndroidManifest.xml). Keep `SCHEDULE_EXACT_ALARM` and the existing user prompt. `USE_EXACT_ALARM` is a Play-restricted clock permission and is already declared without a policy review. Add `USE_FULL_SCREEN_INTENT`. On API 34+, if full-screen intent is not granted, do not crash and do not use overlays: the alarm notification still rings, and tapping it opens the ringing screen. Explain both permissions in a short in-app rationale before the system dialog.

## Ringing UI

- New screen under `lib/features/reminders/presentation/medicine_ringing_screen.dart`, using the existing theme.
- Shows name, strength/dose instructions, meal or interval context, local scheduled time, profile display name loaded **by payload `userId`** (never `activeUserId`), and the local medicine photo.
- Actions: **Taken** (`Alarm.stop`, event status `taken`, adherence row `taken` with `recordedAt`), **Snooze** (package snooze, same alarm id; on `AlarmMoved` with cause `snooze`, update `fireAt` and status `snoozed`), **Dismiss** (`Alarm.stop`, status `dismissed`, adherence `skipped` — not taken). Stop sound and vibration via `Alarm.stop` / package snooze before leaving the screen.
- Missing medicine, profile, image, or bad JSON: fallback copy and Dismiss only. No throw.
- Route `/ringing` is exempt from profile redirects (same idea as `isPrescriptionFlowPath`). Launch from `Alarm.ringing` when the app is already up, and from the Android ring intent when the process starts. Guard so the same alarm id does not push a second screen.
- Android: put `showWhenLocked`, `turnScreenOn`, and the package `com.gdelataillade.alarm.action.RING` filter on **MainActivity** (Flutter), not a second native UI. The package’s dedicated `AlarmActivity` path is a non-Flutter screen; this app needs Drift-backed Flutter UI. `singleTop` stays. Read `alarmId` and open `/ringing`. Do not register a second boot receiver: **alarm 5.15 restores its own `AlarmManager` alarms after boot** and reports `AlarmDropped` (`staleAtBoot`) / `AlarmMoved` on the next `Alarm.init`. On init and on resume / timezone change, reconcile from Drift: recompute future fires with the planner, `Alarm.set` missing ids, `Alarm.stop` pending rows that are past, discontinued, or outside the course. That pass is idempotent. Leave `BootReceiver.kt` unused. Keep listening with `acknowledgeEventsAutomatically: false` and `Alarm.acknowledgeEvent` after the DB write.

## Per-medicine photo (local only)

- Schema **v3**: nullable `medicines.imagePath`. Migration in [`app_database.dart`](lib/data/database/app_database.dart) / [`migrations.dart`](lib/data/database/migrations.dart); extend the existing migration test.
- `MedicineImageStore` beside the prescription store: `{appDocuments}/users/{userId}/medicines/{medicineId}/photo.enc`, same cipher as prescription images. No network URLs.
- On [`MedicineReviewRowCard`](lib/features/prescription/presentation/medicine_review_row_card.dart), after extraction: camera or gallery pick, preview, clear. [`PrescriptionReviewSubmitter`](lib/features/prescription/domain/prescription_review_submitter.dart) copies the temp file into the medicine store and saves `imagePath` on the confirmed `MedicationRecord`.
- Medicine list: thumbnail and a way to add or replace the photo later (still local). Ringing screen decrypts to memory; missing file shows a medication icon.

## Tests

Follow existing `flutter test` style with fakes for the alarm port and in-memory Drift:

- Stable occurrence id and alarm int; reschedule replaces, does not duplicate.
- Payload parse failures; missing medicine; expired course skipped.
- Taken vs dismiss vs snooze DB rows and correct `userId` when it differs from the active profile.
- Reconcile is idempotent and drops past / unconfirmed rows.
- Medicine image path stays under the user directory; confirm persists `imagePath`.

Device checks (not unit-testable): lock-screen full-screen intent, denied exact-alarm and notification permission, reboot, and a timezone change while the app is open.
