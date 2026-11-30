import 'package:medicine_remainder_app/features/medicines/data/medicine_repository.dart';
import 'package:medicine_remainder_app/features/reminders/data/drift_reminder_repository.dart';
import 'package:medicine_remainder_app/features/reminders/data/medicine_alarm_runtime.dart';
import 'package:medicine_remainder_app/features/reminders/domain/reminder_occurrence_id.dart';

/// Removes a confirmed medicine and cancels its pending native alarms.
class MedicineReminderDeleter {
  MedicineReminderDeleter({
    required MedicineRepository medicineRepository,
    required DriftReminderRepository reminderRepository,
    required MedicineAlarmRuntime alarmRuntime,
  })  : _medicineRepository = medicineRepository,
        _reminderRepository = reminderRepository,
        _alarmRuntime = alarmRuntime;

  final MedicineRepository _medicineRepository;
  final DriftReminderRepository _reminderRepository;
  final MedicineAlarmRuntime _alarmRuntime;

  Future<void> delete({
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
    await _medicineRepository.delete(medicineId);
  }
}