import 'package:drift/drift.dart';
import 'package:medicine_remainder_app/data/database/app_database.dart';
import 'package:medicine_remainder_app/data/database/app_database.dart' as drift;
import 'package:medicine_remainder_app/features/reminders/domain/reminder_event.dart';
import 'package:medicine_remainder_app/features/reminders/domain/reminder_event_status.dart';

class DriftReminderRepository {
  DriftReminderRepository(this._db);

  final AppDatabase _db;

  Future<void> upsertPendingEvent({
    required String id,
    required String userId,
    required String medicineId,
    required DateTime fireAt,
    String status = ReminderEventStatus.pending,
  }) async {
    await _db.into(_db.reminderEvents).insertOnConflictUpdate(
          ReminderEventsCompanion(
            id: Value(id),
            userId: Value(userId),
            medicineId: Value(medicineId),
            fireAt: Value(fireAt.toUtc()),
            status: Value(status),
            createdAt: Value(DateTime.now().toUtc()),
          ),
        );
  }

  Future<void> insertPendingEvent({
    required String id,
    required String userId,
    required String medicineId,
    required DateTime fireAt,
  }) {
    return upsertPendingEvent(
      id: id,
      userId: userId,
      medicineId: medicineId,
      fireAt: fireAt,
    );
  }

  Future<ReminderEventRow?> getEvent(String id) async {
    final row = await (_db.select(_db.reminderEvents)
          ..where((tbl) => tbl.id.equals(id)))
        .getSingleOrNull();
    if (row == null) {
      return null;
    }
    return _mapRow(row);
  }

  Future<void> updateEventStatus({
    required String id,
    required String status,
    DateTime? fireAt,
  }) async {
    await (_db.update(_db.reminderEvents)..where((tbl) => tbl.id.equals(id)))
        .write(
      ReminderEventsCompanion(
        status: Value(status),
        fireAt: fireAt == null ? const Value.absent() : Value(fireAt.toUtc()),
      ),
    );
  }

  Future<List<ReminderEventRow>> listCancellableForMedicine(
    String medicineId,
  ) async {
    final rows = await (_db.select(_db.reminderEvents)
          ..where(
            (tbl) =>
                tbl.medicineId.equals(medicineId) &
                (tbl.status.equals(ReminderEventStatus.pending) |
                    tbl.status.equals(ReminderEventStatus.snoozed)),
          ))
        .get();
    return rows.map(_mapRow).toList();
  }

  Future<List<ReminderEventRow>> listPendingForUser(String userId) async {
    final rows = await (_db.select(_db.reminderEvents)
          ..where(
            (tbl) =>
                tbl.userId.equals(userId) &
                (tbl.status.equals(ReminderEventStatus.pending) |
                    tbl.status.equals(ReminderEventStatus.snoozed)),
          ))
        .get();
    return rows.map(_mapRow).toList();
  }

  Future<List<ReminderEventRow>> listAllCancellable() async {
    final rows = await (_db.select(_db.reminderEvents)
          ..where(
            (tbl) =>
                tbl.status.equals(ReminderEventStatus.pending) |
                tbl.status.equals(ReminderEventStatus.snoozed),
          ))
        .get();
    return rows.map(_mapRow).toList();
  }

  Future<List<String>> listEventIdsForMedicine(String medicineId) async {
    final query = _db.select(_db.reminderEvents)
      ..where((tbl) => tbl.medicineId.equals(medicineId));
    final rows = await query.get();
    return rows.map((row) => row.id).toList();
  }

  Future<void> deleteCancellableForMedicine(String medicineId) async {
    await (_db.delete(_db.reminderEvents)
          ..where(
            (tbl) =>
                tbl.medicineId.equals(medicineId) &
                (tbl.status.equals(ReminderEventStatus.pending) |
                    tbl.status.equals(ReminderEventStatus.snoozed)),
          ))
        .go();
  }

  Future<void> deleteEventsForMedicine(String medicineId) async {
    await (_db.delete(_db.reminderEvents)
          ..where((tbl) => tbl.medicineId.equals(medicineId)))
        .go();
  }

  Future<void> deletePastPending({required DateTime before}) async {
    await (_db.delete(_db.reminderEvents)
          ..where(
            (tbl) =>
                (tbl.status.equals(ReminderEventStatus.pending) |
                    tbl.status.equals(ReminderEventStatus.snoozed)) &
                tbl.fireAt.isSmallerThanValue(before.toUtc()),
          ))
        .go();
  }

  ReminderEventRow _mapRow(drift.ReminderEvent row) {
    return ReminderEventRow(
      id: row.id,
      userId: row.userId,
      medicineId: row.medicineId,
      fireAt: row.fireAt.toLocal(),
      status: row.status,
      createdAt: row.createdAt.toLocal(),
    );
  }
}