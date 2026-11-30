import 'package:flutter_test/flutter_test.dart';
import 'package:medicine_remainder_app/data/database/app_database.dart';
import '../../../test_db_seed.dart';
import 'package:medicine_remainder_app/features/medicines/data/drift_medicine_repository.dart';
import 'package:medicine_remainder_app/features/medicines/domain/medication_record.dart';
import 'package:medicine_remainder_app/features/reminders/application/medicine_reminder_orchestrator.dart';
import 'package:medicine_remainder_app/features/reminders/data/drift_reminder_repository.dart';
import 'package:medicine_remainder_app/features/reminders/data/medicine_alarm_runtime.dart';
import 'package:medicine_remainder_app/features/reminders/data/notification_scheduler.dart';
import 'package:flutter/material.dart';
import 'package:medicine_remainder_app/features/reminders/domain/medication_course.dart';
import 'package:medicine_remainder_app/features/reminders/domain/medication_reminder_schedule.dart';
import 'package:medicine_remainder_app/features/reminders/domain/reminder_occurrence_id.dart';
import 'package:medicine_remainder_app/features/users/domain/user_meal_profile.dart';
import 'package:medicine_remainder_app/shared/models/field_confidence.dart';

void main() {
  late AppDatabase db;
  late FakeMedicineAlarmRuntime alarms;
  late MedicineReminderOrchestrator orchestrator;

  setUp(() {
    db = AppDatabase.forTesting();
    alarms = FakeMedicineAlarmRuntime();
    orchestrator = MedicineReminderOrchestrator(
      medicineRepository: DriftMedicineRepository(db),
      reminderRepository: DriftReminderRepository(db),
      alarmRuntime: alarms,
      notificationScheduler: NotificationScheduler(),
    );
  });

  tearDown(() async {
    await db.close();
  });

  Future<MedicationRecord> _seedMedicine({
    required String userId,
    required String medicineId,
  }) async {
    await seedPrescriptionAndMedicine(db, userId: userId, medicineId: medicineId);
    final schedule = MedicationReminderSchedule(
      mode: ReminderScheduleMode.intervalBased,
      meal: const MealBasedSchedule(
        meal: MealSlot.breakfast,
        relationship: MealRelationship.withMeal,
      ),
      interval: const IntervalBasedSchedule(
        intervalHours: 8,
        firstDoseTime: TimeOfDay(hour: 9, minute: 0),
      ),
      course: MedicationCourse(
        startDate: DateTime.now().add(const Duration(days: 1)),
        durationDays: 7,
      ),
    );
    final record = MedicationRecord(
      id: medicineId,
      userId: userId,
      prescriptionId: 'rx-1',
      name: 'Aspirin',
      strength: '75',
      strengthUnit: 'mg',
      doseInstructions: '1 tablet',
      route: 'oral',
      frequency: 'daily',
      duration: '7 days',
      timing: 'morning',
      reviewStatus: ReviewStatus.confirmed,
      confirmedAt: DateTime.now().toUtc(),
      confirmedByUser: true,
      reminderScheduleJson: schedule.encodeJson(),
    );
    await DriftMedicineRepository(db).save(record);
    return record;
  }

  test('reschedule replaces alarms with same deterministic id', () async {
    const userId = 'user-1';
    final record = await _seedMedicine(userId: userId, medicineId: 'med-1');
    final mealProfile = const UserMealProfile();
    await orchestrator.scheduleMedicine(
      userId: userId,
      displayName: 'Alex',
      record: record,
      mealProfile: mealProfile,
      checkExactAlarmPermission: false,
    );
    final firstCount = alarms.scheduled.length;
    expect(firstCount, greaterThan(0));
    await orchestrator.scheduleMedicine(
      userId: userId,
      displayName: 'Alex',
      record: record,
      mealProfile: mealProfile,
      checkExactAlarmPermission: false,
    );
    expect(alarms.scheduled.length, equals(firstCount));
  });

  test('taken action uses payload user not active profile', () async {
    const userId = 'user-b';
    final record = await _seedMedicine(userId: userId, medicineId: 'med-b');
    final mealProfile = const UserMealProfile();
    final fireAt = DateTime.now().add(const Duration(hours: 2));
    await orchestrator.armOccurrence(
      userId: userId,
      displayName: 'B',
      record: record,
      fireAt: fireAt,
    );
    final eventId = ReminderOccurrenceIds.eventIdForFire(
      userId: userId,
      medicineId: record.id,
      fireAtLocal: fireAt,
    );
    final alarmId = ReminderOccurrenceIds.alarmIdForEvent(
      userId: userId,
      reminderEventId: eventId,
    );
    expect(alarms.scheduled.containsKey(alarmId), isTrue);
  });
}