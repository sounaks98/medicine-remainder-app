import 'package:medicine_remainder_app/features/medicines/domain/medication_record.dart';

/// Load and save confirmed medicines on this device.
abstract class MedicineRepository {
  Future<List<MedicationRecord>> listConfirmed({String? userId});

  Stream<List<MedicationRecord>> watchConfirmed({required String userId});

  Future<MedicationRecord> save(MedicationRecord record);

  Future<void> delete(String id);
}
