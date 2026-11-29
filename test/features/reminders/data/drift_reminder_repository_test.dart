import 'package:flutter_test/flutter_test.dart';
import 'package:medicine_remainder_app/data/database/app_database.dart';
import '../../../test_db_seed.dart';
import 'package:medicine_remainder_app/features/reminders/data/drift_reminder_repository.dart';
import 'package:medicine_remainder_app/features/reminders/domain/reminder_event_status.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase.forTesting();
  });

  tearDown(() async {
    await db.close();
  });

  test('upsert pending event round trips', () async {
    await seedPrescriptionAndMedicine(
      db,
      userId: 'user-1',
      medicineId: 'med-1',
    );
    final repo = DriftReminderRepository(db);
    final fireAt = DateTime(2030, 1, 2, 9);
    await repo.upsertPendingEvent(
      id: 'evt-1',
      userId: 'user-1',
      medicineId: 'med-1',
      fireAt: fireAt,
    );
    final row = await repo.getEvent('evt-1');
    expect(row?.status, ReminderEventStatus.pending);
    expect(row?.fireAt, fireAt);
  });
}