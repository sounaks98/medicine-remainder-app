import 'package:flutter_test/flutter_test.dart';
import 'package:medicine_remainder_app/data/database/app_database.dart';
import '../../../test_db_seed.dart';
import 'package:medicine_remainder_app/features/medicines/data/drift_medicine_repository.dart';
import 'package:medicine_remainder_app/features/medicines/domain/medication_record.dart';
import 'package:medicine_remainder_app/features/reminders/application/medicine_reminder_orchestrator.dart';
import 'package:medicine_remainder_app/features/reminders/data/drift_reminder_repository.dart';
import 'package:medicine_remainder_app/features/reminders/data/medicine_alarm_runtime.dart';
import 'package:medicine_remainder_app/features/reminders/data/notification_scheduler.dart';
import 'package:medicine_remainder_app/features/reminders/data/reminder_reconciliation.dart';
import 'package:medicine_remainder_app/features/reminders/domain/medication_reminder_schedule.dart';
import 'package:medicine_remainder_app/features/users/data/drift_user_repository.dart';
import 'package:flutter/material.dart';
import 'package:medicine_remainder_app/features/reminders/domain/medication_course.dart';
import 'package:medicine_remainder_app/shared/models/field_confidence.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:medicine_remainder_app/features/users/data/user_meal_profile_store.dart';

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

  test('reconcile is idempotent', () async {
    const userId = 'user-1';
    await seedPrescriptionAndMedicine(db, userId: userId, medicineId: 'med-1');
    final users = DriftUserRepository(db);
    final schedule = MedicationReminderSchedule(
      mode: ReminderScheduleMode.intervalBased,
      meal: const MealBasedSchedule(
        meal: MealSlot.breakfast,
        relationship: MealRelationship.withMeal,
      ),
      interval: const IntervalBasedSchedule(
        intervalHours: 12,
        firstDoseTime: TimeOfDay(hour: 10, minute: 0),
      ),
      course: MedicationCourse(
        startDate: DateTime.now().add(const Duration(days: 1)),
        durationDays: 14,
      ),
    );
    final record = MedicationRecord(
      id: 'med-1',
      userId: userId,
      prescriptionId: 'rx-1',
      name: 'Med',
      strength: '5',
      strengthUnit: 'mg',
      doseInstructions: '1',
      route: 'oral',
      frequency: 'daily',
      duration: '7 days',
      timing: 'am',
      reviewStatus: ReviewStatus.confirmed,
      confirmedAt: DateTime.now().toUtc(),
      confirmedByUser: true,
      reminderScheduleJson: schedule.encodeJson(),
    );
    await DriftMedicineRepository(db).save(record);

    final orchestrator = MedicineReminderOrchestrator(
      medicineRepository: DriftMedicineRepository(db),
      reminderRepository: DriftReminderRepository(db),
      alarmRuntime: alarms,
      notificationScheduler: NotificationScheduler(),
    );
    SharedPreferences.setMockInitialValues({});
    final mealStore = UserMealProfileStore(await SharedPreferences.getInstance());
    final reconcile = ReminderReconciliation(
      userRepository: users,
      medicineRepository: DriftMedicineRepository(db),
      mealProfileStore: mealStore,
      orchestrator: orchestrator,
      reminderRepository: DriftReminderRepository(db),
      alarmRuntime: alarms,
    );

    await reconcile.reconcileAll();
    final afterFirst = alarms.scheduled.length;
    await reconcile.reconcileAll();
    expect(alarms.scheduled.length, equals(afterFirst));
  });
}