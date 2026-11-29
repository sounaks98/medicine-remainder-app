import 'package:flutter_test/flutter_test.dart';
import 'package:medicine_remainder_app/data/database/app_database.dart';
import '../../../test_db_seed.dart';
import 'package:medicine_remainder_app/features/reminders/application/medicine_ringing_actions.dart';
import 'package:medicine_remainder_app/features/reminders/data/drift_adherence_repository.dart';
import 'package:medicine_remainder_app/features/reminders/data/drift_reminder_repository.dart';
import 'package:medicine_remainder_app/features/reminders/data/medicine_alarm_runtime.dart';
import 'package:medicine_remainder_app/features/reminders/domain/adherence_status.dart';
import 'package:medicine_remainder_app/features/reminders/domain/reminder_alarm_payload.dart';
import 'package:medicine_remainder_app/features/reminders/domain/reminder_event_status.dart';

void main() {
  late AppDatabase db;
  late FakeMedicineAlarmRuntime alarms;

  setUp(() {
    db = AppDatabase.forTesting();
    alarms = FakeMedicineAlarmRuntime();
  });

  tearDown(() async {
    await db.close();
  });

  test('taken and dismiss write adherence for payload user', () async {
    const userId = 'user-x';
    await seedPrescriptionAndMedicine(db, userId: userId, medicineId: 'med-1');
    final reminders = DriftReminderRepository(db);
    const eventId = 'event-1';
    await reminders.upsertPendingEvent(
      id: eventId,
      userId: userId,
      medicineId: 'med-1',
      fireAt: DateTime.now().add(const Duration(hours: 1)),
    );
    final payload = ReminderAlarmPayload(
      userId: userId,
      medicineId: 'med-1',
      reminderEventId: eventId,
      scheduledAt: DateTime.now(),
    );
    final actions = MedicineRingingActions(
      reminderRepository: reminders,
      adherenceRepository: DriftAdherenceRepository(db),
      alarmRuntime: alarms,
    );
    await actions.markTaken(payload);
    final event = await reminders.getEvent(eventId);
    expect(event?.status, ReminderEventStatus.taken);
    final rows = await db.select(db.adherenceEntries).get();
    expect(rows, hasLength(1));
    expect(rows.first.userId, userId);
    expect(rows.first.status, AdherenceStatus.taken);
  });
}