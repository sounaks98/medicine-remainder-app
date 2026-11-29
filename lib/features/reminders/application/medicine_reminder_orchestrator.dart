import 'package:medicine_remainder_app/features/medicines/data/medicine_repository.dart';
import 'package:medicine_remainder_app/features/medicines/domain/medication_record.dart';
import 'package:medicine_remainder_app/features/reminders/data/drift_reminder_repository.dart';
import 'package:medicine_remainder_app/features/reminders/data/medicine_alarm_runtime.dart';
import 'package:medicine_remainder_app/features/reminders/data/notification_scheduler.dart';
import 'package:medicine_remainder_app/features/reminders/domain/medication_reminder_schedule.dart';
import 'package:medicine_remainder_app/features/reminders/domain/meal_schedule_resolver.dart';
import 'package:medicine_remainder_app/features/reminders/domain/medicine_schedule_result.dart';
import 'package:medicine_remainder_app/features/reminders/domain/reminder_alarm_payload.dart';
import 'package:medicine_remainder_app/features/reminders/domain/reminder_notification_copy.dart';
import 'package:medicine_remainder_app/features/reminders/domain/reminder_occurrence_id.dart';
import 'package:medicine_remainder_app/features/reminders/domain/reminder_schedule_planner.dart';
import 'package:medicine_remainder_app/features/users/domain/user_meal_profile.dart';

/// Schedules and cancels native medicine alarms for confirmed medicines.
class MedicineReminderOrchestrator {
  MedicineReminderOrchestrator({
    required MedicineRepository medicineRepository,
    required DriftReminderRepository reminderRepository,
    required MedicineAlarmRuntime alarmRuntime,
    required NotificationScheduler notificationScheduler,
  })  : _medicineRepository = medicineRepository,
        _reminderRepository = reminderRepository,
        _alarmRuntime = alarmRuntime,
        _notificationScheduler = notificationScheduler;

  final MedicineRepository _medicineRepository;
  final DriftReminderRepository _reminderRepository;
  final MedicineAlarmRuntime _alarmRuntime;
  final NotificationScheduler _notificationScheduler;

  static const _maxNotificationsPerMedicine = 128;
  static const _planner = ReminderSchedulePlanner();

  Future<void> cancelPendingForMedicine({
    required String userId,
    required String medicineId,
  }) async {
    final events =
        await _reminderRepository.listCancellableForMedicine(medicineId);
    for (final event in events) {
      final alarmId = ReminderOccurrenceIds.alarmIdForEvent(
        userId: userId,
        reminderEventId: event.id,
      );
      await _alarmRuntime.stop(alarmId);
    }
    await _reminderRepository.deleteCancellableForMedicine(medicineId);
  }

  Future<MedicineScheduleResult> scheduleMedicine({
    required String userId,
    required String displayName,
    required MedicationRecord record,
    required UserMealProfile mealProfile,
    bool checkExactAlarmPermission = true,
  }) async {
    final schedule = MedicationReminderSchedule.decodeJson(
      record.reminderScheduleJson,
    );
    if (schedule == null) {
      return const MedicineScheduleResult(scheduledCount: 0);
    }

    _validateMealSchedule(schedule, mealProfile);

    if (checkExactAlarmPermission) {
      final canExact = await _notificationScheduler.canScheduleExactAlarms();
      if (!canExact) {
        return const MedicineScheduleResult(
          scheduledCount: 0,
          failure: MedicineScheduleFailure.exactAlarmPermissionMissing,
        );
      }
    }

    final now = DateTime.now();
    final fireTimes = _planner
        .expand(schedule: schedule, mealProfile: mealProfile)
        .where((t) => t.isAfter(now))
        .take(_maxNotificationsPerMedicine);

    final title = ReminderNotificationCopy.title(displayName: displayName);
    final body = ReminderNotificationCopy.body(medicine: record);

    var scheduled = 0;
    for (final fireAt in fireTimes) {
      final eventId = ReminderOccurrenceIds.eventIdForFire(
        userId: userId,
        medicineId: record.id,
        fireAtLocal: fireAt,
      );
      final alarmId = ReminderOccurrenceIds.alarmIdForEvent(
        userId: userId,
        reminderEventId: eventId,
      );
      final payload = ReminderAlarmPayload(
        userId: userId,
        medicineId: record.id,
        reminderEventId: eventId,
        scheduledAt: fireAt,
      );
      final armed = await _alarmRuntime.setAlarm(
        alarmId: alarmId,
        fireAtLocal: fireAt,
        title: title,
        body: body,
        payload: payload,
      );
      if (!armed) {
        return MedicineScheduleResult(
          scheduledCount: scheduled,
          failure: MedicineScheduleFailure.alarmSetFailed,
        );
      }
      await _reminderRepository.upsertPendingEvent(
        id: eventId,
        userId: userId,
        medicineId: record.id,
        fireAt: fireAt,
      );
      scheduled++;
    }
    return MedicineScheduleResult(scheduledCount: scheduled);
  }

  Future<int> rescheduleAllForUser({
    required String userId,
    required String displayName,
    required UserMealProfile mealProfile,
  }) async {
    final medicines =
        await _medicineRepository.listConfirmed(userId: userId);
    var total = 0;
    for (final record in medicines) {
      await cancelPendingForMedicine(userId: userId, medicineId: record.id);
      final result = await scheduleMedicine(
        userId: userId,
        displayName: displayName,
        record: record,
        mealProfile: mealProfile,
        checkExactAlarmPermission: false,
      );
      total += result.scheduledCount;
    }
    return total;
  }

  void _validateMealSchedule(
    MedicationReminderSchedule schedule,
    UserMealProfile mealProfile,
  ) {
    if (schedule.mode != ReminderScheduleMode.mealBased) {
      return;
    }
    if (!mealProfile.isMealConfigured(schedule.meal.meal)) {
      throw StateError(
        'Set ${schedule.meal.meal.label.toLowerCase()} time in profile settings '
        'before using meal-based reminders.',
      );
    }
  }

  int countUpcoming({
    required MedicationReminderSchedule schedule,
    required UserMealProfile mealProfile,
  }) {
    if (schedule.mode == ReminderScheduleMode.mealBased &&
        !mealProfile.isMealConfigured(schedule.meal.meal)) {
      return 0;
    }
    try {
      return _planner
          .expand(schedule: schedule, mealProfile: mealProfile)
          .where((t) => t.isAfter(DateTime.now()))
          .take(_maxNotificationsPerMedicine)
          .length;
    } on MissingMealTimeException {
      return 0;
    }
  }

  /// Expected future fire times for a confirmed medicine (used by reconciliation).
  Future<bool> armOccurrence({
    required String userId,
    required String displayName,
    required MedicationRecord record,
    required DateTime fireAt,
  }) async {
    final eventId = ReminderOccurrenceIds.eventIdForFire(
      userId: userId,
      medicineId: record.id,
      fireAtLocal: fireAt,
    );
    final alarmId = ReminderOccurrenceIds.alarmIdForEvent(
      userId: userId,
      reminderEventId: eventId,
    );
    final title = ReminderNotificationCopy.title(displayName: displayName);
    final body = ReminderNotificationCopy.body(medicine: record);
    final payload = ReminderAlarmPayload(
      userId: userId,
      medicineId: record.id,
      reminderEventId: eventId,
      scheduledAt: fireAt,
    );
    final armed = await _alarmRuntime.setAlarm(
      alarmId: alarmId,
      fireAtLocal: fireAt,
      title: title,
      body: body,
      payload: payload,
    );
    if (!armed) {
      return false;
    }
    await _reminderRepository.upsertPendingEvent(
      id: eventId,
      userId: userId,
      medicineId: record.id,
      fireAt: fireAt,
    );
    return true;
  }

  List<DateTime> planFutureFires({
    required MedicationRecord record,
    required UserMealProfile mealProfile,
  }) {
    final schedule = MedicationReminderSchedule.decodeJson(
      record.reminderScheduleJson,
    );
    if (schedule == null) {
      return const [];
    }
    final now = DateTime.now();
    return _planner
        .expand(schedule: schedule, mealProfile: mealProfile)
        .where((t) => t.isAfter(now))
        .take(_maxNotificationsPerMedicine)
        .toList();
  }
}