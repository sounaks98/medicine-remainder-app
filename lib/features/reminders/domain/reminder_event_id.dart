/// Stable local notification ids scoped per user + reminder event row.
abstract final class ReminderNotificationIds {
  static int forEvent({
    required String userId,
    required String reminderEventId,
  }) {
    final hash = Object.hash(userId, reminderEventId) & 0x7fffffff;
    return hash == 0 ? 1 : hash;
  }
}
