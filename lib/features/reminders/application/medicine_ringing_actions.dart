import 'package:medicine_remainder_app/features/reminders/data/drift_adherence_repository.dart';
import 'package:medicine_remainder_app/features/reminders/data/drift_reminder_repository.dart';
import 'package:medicine_remainder_app/features/reminders/data/medicine_alarm_runtime.dart';
import 'package:medicine_remainder_app/features/reminders/domain/adherence_status.dart';
import 'package:medicine_remainder_app/features/reminders/domain/reminder_alarm_payload.dart';
import 'package:medicine_remainder_app/features/reminders/domain/reminder_event_status.dart';
import 'package:medicine_remainder_app/features/reminders/domain/reminder_occurrence_id.dart';

class MedicineRingingActions {
  MedicineRingingActions({
    required DriftReminderRepository reminderRepository,
    required DriftAdherenceRepository adherenceRepository,
    required MedicineAlarmRuntime alarmRuntime,
  })  : _reminderRepository = reminderRepository,
        _adherenceRepository = adherenceRepository,
        _alarmRuntime = alarmRuntime;

  final DriftReminderRepository _reminderRepository;
  final DriftAdherenceRepository _adherenceRepository;
  final MedicineAlarmRuntime _alarmRuntime;

  Future<void> markTaken(ReminderAlarmPayload payload) async {
    await _stopAlarm(payload);
    await _reminderRepository.updateEventStatus(
      id: payload.reminderEventId,
      status: ReminderEventStatus.taken,
    );
    await _adherenceRepository.record(
      userId: payload.userId,
      reminderEventId: payload.reminderEventId,
      status: AdherenceStatus.taken,
    );
  }

  Future<void> markDismissed(ReminderAlarmPayload payload) async {
    await _stopAlarm(payload);
    await _reminderRepository.updateEventStatus(
      id: payload.reminderEventId,
      status: ReminderEventStatus.dismissed,
    );
    await _adherenceRepository.record(
      userId: payload.userId,
      reminderEventId: payload.reminderEventId,
      status: AdherenceStatus.skipped,
    );
  }

  Future<void> _stopAlarm(ReminderAlarmPayload payload) async {
    final alarmId = ReminderOccurrenceIds.alarmIdForEvent(
      userId: payload.userId,
      reminderEventId: payload.reminderEventId,
    );
    await _alarmRuntime.stop(alarmId);
  }
}