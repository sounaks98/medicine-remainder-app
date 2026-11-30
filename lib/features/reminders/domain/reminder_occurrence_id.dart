import 'package:medicine_remainder_app/features/reminders/domain/reminder_event_id.dart';
import 'package:uuid/uuid.dart';

/// Stable reminder event and alarm ids derived from schedule instants.
abstract final class ReminderOccurrenceIds {
  static const _uuid = Uuid();
  static const _namespace = '6ba7b810-9dad-11d1-80b4-00c04fd430c8';

  static String eventIdForFire({
    required String userId,
    required String medicineId,
    required DateTime fireAtLocal,
  }) {
    final truncated = _truncateToSecond(fireAtLocal);
    final key =
        '$userId|$medicineId|${truncated.toIso8601String()}';
    return _uuid.v5(_namespace, key);
  }

  static int alarmIdForEvent({
    required String userId,
    required String reminderEventId,
  }) {
    return ReminderNotificationIds.forEvent(
      userId: userId,
      reminderEventId: reminderEventId,
    );
  }

  static DateTime _truncateToSecond(DateTime value) {
    return DateTime(
      value.year,
      value.month,
      value.day,
      value.hour,
      value.minute,
      value.second,
    );
  }
}