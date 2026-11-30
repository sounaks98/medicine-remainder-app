/// Outcome of attempting to arm medicine dose alarms for one medicine.
enum MedicineScheduleFailure {
  exactAlarmPermissionMissing,
  alarmSetFailed,
}

class MedicineScheduleResult {
  const MedicineScheduleResult({
    required this.scheduledCount,
    this.failure,
  });

  final int scheduledCount;
  final MedicineScheduleFailure? failure;

  bool get isSuccess => failure == null && scheduledCount > 0;

  bool get permissionMissing =>
      failure == MedicineScheduleFailure.exactAlarmPermissionMissing;
}