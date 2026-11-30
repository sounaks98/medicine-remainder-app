import 'package:flutter_test/flutter_test.dart';
import 'package:medicine_remainder_app/features/reminders/domain/reminder_occurrence_id.dart';

void main() {
  test('occurrence id is stable for same user medicine and second', () {
    final fireAt = DateTime(2026, 6, 1, 8, 30, 45);
    final a = ReminderOccurrenceIds.eventIdForFire(
      userId: 'user-a',
      medicineId: 'med-1',
      fireAtLocal: fireAt,
    );
    final b = ReminderOccurrenceIds.eventIdForFire(
      userId: 'user-a',
      medicineId: 'med-1',
      fireAtLocal: fireAt,
    );
    expect(a, equals(b));
  });

  test('occurrence id differs across users at same instant', () {
    final fireAt = DateTime(2026, 6, 1, 8, 30);
    final a = ReminderOccurrenceIds.eventIdForFire(
      userId: 'user-a',
      medicineId: 'med-1',
      fireAtLocal: fireAt,
    );
    final b = ReminderOccurrenceIds.eventIdForFire(
      userId: 'user-b',
      medicineId: 'med-1',
      fireAtLocal: fireAt,
    );
    expect(a, isNot(equals(b)));
  });

  test('alarm id is never zero', () {
    final id = ReminderOccurrenceIds.alarmIdForEvent(
      userId: 'user',
      reminderEventId: '00000000-0000-4000-8000-000000000000',
    );
    expect(id, isNot(0));
  });
}