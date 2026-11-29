import 'dart:convert';

/// Small JSON payload stored on native alarm settings.
class ReminderAlarmPayload {
  const ReminderAlarmPayload({
    required this.userId,
    required this.medicineId,
    required this.reminderEventId,
    required this.scheduledAt,
  });

  final String userId;
  final String medicineId;
  final String reminderEventId;
  final DateTime scheduledAt;

  String encode() {
  return jsonEncode({
      'userId': userId,
      'medicineId': medicineId,
      'reminderEventId': reminderEventId,
      'scheduledAt': scheduledAt.toIso8601String(),
    });
  }

  static ReminderAlarmPayload? tryDecode(String? raw) {
    if (raw == null || raw.isEmpty) {
      return null;
    }
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final scheduledRaw = map['scheduledAt'] as String?;
      if (scheduledRaw == null) {
        return null;
      }
      return ReminderAlarmPayload(
        userId: map['userId'] as String? ?? '',
        medicineId: map['medicineId'] as String? ?? '',
        reminderEventId: map['reminderEventId'] as String? ?? '',
        scheduledAt: DateTime.parse(scheduledRaw),
      );
    } on Object {
      return null;
    }
  }
}