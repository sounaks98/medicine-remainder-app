/// Reminder event row status strings stored in Drift.
abstract final class ReminderEventStatus {
  static const pending = 'pending';
  static const snoozed = 'snoozed';
  static const taken = 'taken';
  static const dismissed = 'dismissed';

  static bool isCancellable(String status) {
    return status == pending || status == snoozed;
  }
}