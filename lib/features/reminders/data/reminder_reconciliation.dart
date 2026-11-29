import 'package:alarm/model/alarm_event.dart';
import 'package:medicine_remainder_app/features/medicines/data/medicine_repository.dart';
import 'package:medicine_remainder_app/features/medicines/domain/medication_record.dart';
import 'package:medicine_remainder_app/features/reminders/application/medicine_reminder_orchestrator.dart';
import 'package:medicine_remainder_app/features/reminders/data/drift_reminder_repository.dart';
import 'package:medicine_remainder_app/features/reminders/data/medicine_alarm_runtime.dart';
import 'package:medicine_remainder_app/features/reminders/domain/reminder_alarm_payload.dart';
import 'package:medicine_remainder_app/features/reminders/domain/reminder_event_status.dart';
import 'package:medicine_remainder_app/features/reminders/domain/reminder_occurrence_id.dart';
import 'package:medicine_remainder_app/features/users/data/user_meal_profile_store.dart';
import 'package:medicine_remainder_app/features/users/data/user_repository.dart';

/// Keeps Drift pending rows and native alarms aligned with the planner.
class ReminderReconciliation {
  ReminderReconciliation({
    required UserRepository userRepository,
    required MedicineRepository medicineRepository,
    required UserMealProfileStore mealProfileStore,
    required MedicineReminderOrchestrator orchestrator,
    required DriftReminderRepository reminderRepository,
    required MedicineAlarmRuntime alarmRuntime,
  })  : _userRepository = userRepository,
        _medicineRepository = medicineRepository,
        _mealProfileStore = mealProfileStore,
        _orchestrator = orchestrator,
        _reminderRepository = reminderRepository,
        _alarmRuntime = alarmRuntime;

  final UserRepository _userRepository;
  final MedicineRepository _medicineRepository;
  final UserMealProfileStore _mealProfileStore;
  final MedicineReminderOrchestrator _orchestrator;
  final DriftReminderRepository _reminderRepository;
  final MedicineAlarmRuntime _alarmRuntime;

  Future<void> reconcileAll() async {
    final medicines = await _medicineRepository.listConfirmed();
    final byUser = <String, List<MedicationRecord>>{};
    for (final record in medicines) {
      byUser.putIfAbsent(record.userId, () => []).add(record);
    }

    final now = DateTime.now();
    for (final entry in byUser.entries) {
      final userId = entry.key;
      final user = await _userRepository.getUser(userId);
      if (user == null) {
        continue;
      }
      final mealProfile = _mealProfileStore.read(userId);
      final records = entry.value;
      final expectedIds = <String>{};

      for (final record in records) {
        final fires = _orchestrator.planFutureFires(
          record: record,
          mealProfile: mealProfile,
        );
        for (final fireAt in fires) {
          final eventId = ReminderOccurrenceIds.eventIdForFire(
            userId: userId,
            medicineId: record.id,
            fireAtLocal: fireAt,
          );
          expectedIds.add(eventId);
          await _orchestrator.armOccurrence(
            userId: userId,
            displayName: user.displayName,
            record: record,
            fireAt: fireAt,
          );
        }
      }

      final pending = await _reminderRepository.listPendingForUser(userId);
      for (final event in pending) {
        final keepSnoozed = event.status == ReminderEventStatus.snoozed &&
            event.fireAt.isAfter(now);
        if (keepSnoozed) {
          continue;
        }
        final stale = !expectedIds.contains(event.id) || !event.fireAt.isAfter(now);
        if (!stale) {
          continue;
        }
        final alarmId = ReminderOccurrenceIds.alarmIdForEvent(
          userId: userId,
          reminderEventId: event.id,
        );
        await _alarmRuntime.stop(alarmId);
        await _reminderRepository.updateEventStatus(
          id: event.id,
          status: ReminderEventStatus.dismissed,
        );
      }
    }
  }

  Future<void> handleAlarmEvent(AlarmEvent event) async {
    switch (event) {
      case AlarmMoved():
        if (event.cause == AlarmEventCause.snooze) {
          final match = await _eventForAlarmId(event.id);
          if (match != null) {
            await _reminderRepository.updateEventStatus(
              id: match.reminderEventId,
              status: ReminderEventStatus.snoozed,
              fireAt: event.nextRingAt,
            );
          }
        }
      case AlarmDropped():
        final match = await _eventForAlarmId(event.id);
        if (match != null) {
          await _reminderRepository.updateEventStatus(
            id: match.reminderEventId,
            status: ReminderEventStatus.dismissed,
          );
        }
    }
    await _alarmRuntime.acknowledgeEvent(event);
  }

  Future<ReminderAlarmPayload?> _eventForAlarmId(int alarmId) async {
    final pending = await _reminderRepository.listAllCancellable();
    for (final row in pending) {
      final id = ReminderOccurrenceIds.alarmIdForEvent(
        userId: row.userId,
        reminderEventId: row.id,
      );
      if (id == alarmId) {
        return ReminderAlarmPayload(
          userId: row.userId,
          medicineId: row.medicineId,
          reminderEventId: row.id,
          scheduledAt: row.fireAt,
        );
      }
    }
    return null;
  }
}