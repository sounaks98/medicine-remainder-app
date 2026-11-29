class ReminderEventRow {
  const ReminderEventRow({
    required this.id,
    required this.userId,
    required this.medicineId,
    required this.fireAt,
    required this.status,
    required this.createdAt,
  });

  final String id;
  final String userId;
  final String medicineId;
  final DateTime fireAt;
  final String status;
  final DateTime createdAt;
}