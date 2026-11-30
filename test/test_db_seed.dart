import 'package:drift/drift.dart';
import 'package:medicine_remainder_app/data/database/app_database.dart';
import 'package:medicine_remainder_app/data/database/user_bootstrap.dart';

Future<void> seedPrescriptionAndMedicine(
  AppDatabase db, {
  required String userId,
  required String medicineId,
  String prescriptionId = 'rx-1',
}) async {
  await ensureUserExists(db, userId);
  final now = DateTime.now().toUtc();
  await db.into(db.prescriptions).insertOnConflictUpdate(
        PrescriptionsCompanion(
          id: Value(prescriptionId),
          userId: Value(userId),
          capturedAt: Value(now),
          source: const Value('test'),
          imagePath: const Value('tmp/img'),
          reviewStatus: const Value('confirmed'),
          createdAt: Value(now),
          updatedAt: Value(now),
        ),
      );
  await db.into(db.medicines).insertOnConflictUpdate(
        MedicinesCompanion(
          id: Value(medicineId),
          userId: Value(userId),
          prescriptionId: Value(prescriptionId),
          name: const Value('Test med'),
          strength: const Value('1'),
          strengthUnit: const Value('mg'),
          doseInstructions: const Value('1'),
          route: const Value('oral'),
          frequency: const Value('daily'),
          duration: const Value('7 days'),
          timing: const Value('am'),
          reviewStatus: const Value('confirmed'),
          frequencyConfidence: const Value('known'),
        ),
      );
}