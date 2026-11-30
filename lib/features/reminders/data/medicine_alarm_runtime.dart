import 'dart:async';

import 'package:alarm/alarm.dart';
import 'package:alarm/model/alarm_event.dart';
import 'package:alarm/utils/alarm_set.dart';
import 'package:flutter/foundation.dart';
import 'package:medicine_remainder_app/features/reminders/domain/reminder_alarm_payload.dart';

/// Testable port around the `alarm` plugin static API.
abstract class MedicineAlarmRuntime {
  Future<void> init({bool acknowledgeEventsAutomatically = false});

  Future<bool> setAlarm({
    required int alarmId,
    required DateTime fireAtLocal,
    required String title,
    required String body,
    required ReminderAlarmPayload payload,
    String? assetAudioPath,
  });

  Future<bool> stop(int alarmId);

  Stream<AlarmEvent> get events;

  Stream<AlarmSet> get ringing;

  Future<void> acknowledgeEvent(AlarmEvent event);
}

class PluginMedicineAlarmRuntime implements MedicineAlarmRuntime {
  static const bundledRingtoneAsset = 'assets/alarm/Homecoming.mp3';

  static const _snoozeDuration = Duration(minutes: 5);

  @override
  Future<void> init({bool acknowledgeEventsAutomatically = false}) {
    return Alarm.init(
      acknowledgeEventsAutomatically: acknowledgeEventsAutomatically,
    );
  }

  @override
  Stream<AlarmEvent> get events => Alarm.events;

  @override
  Stream<AlarmSet> get ringing => Alarm.ringing;

  @override
  Future<void> acknowledgeEvent(AlarmEvent event) {
    return Alarm.acknowledgeEvent(event);
  }

  @override
  Future<bool> setAlarm({
    required int alarmId,
    required DateTime fireAtLocal,
    required String title,
    required String body,
    required ReminderAlarmPayload payload,
    String? assetAudioPath,
  }) async {
    if (kIsWeb) {
      return false;
    }
    final settings = AlarmSettings(
      id: alarmId,
      dateTime: fireAtLocal,
      assetAudioPath: assetAudioPath ?? bundledRingtoneAsset,
      volumeSettings: const VolumeSettings.fixed(),
      notificationSettings: NotificationSettings(
        title: title,
        body: body,
        stopButton: 'Taken',
        androidSnoozeButton: 'Snooze',
        androidStopAlarmOnDismiss: false,
      ),
      loopAudio: true,
      vibrate: true,
      androidFullScreenIntent: true,
      androidSnoozeDuration: _snoozeDuration,
      allowSameSecondScheduling: true,
      allowAlarmOverlap: false,
      payload: payload.encode(),
    );
  try {
      return await Alarm.set(alarmSettings: settings);
    } on Object {
      return false;
    }
  }

  @override
  Future<bool> stop(int alarmId) {
    return Alarm.stop(alarmId);
  }
}

/// In-memory alarm runtime for unit tests.
class FakeMedicineAlarmRuntime implements MedicineAlarmRuntime {
  final scheduled = <int, _ScheduledAlarm>{};
  final stopped = <int>[];

  @override
  Future<void> acknowledgeEvent(AlarmEvent event) async {}

  final _eventController = StreamController<AlarmEvent>.broadcast();

  @override
  Stream<AlarmEvent> get events => _eventController.stream;

  @override
  Stream<AlarmSet> get ringing => const Stream<AlarmSet>.empty();

  @override
  Future<void> init({bool acknowledgeEventsAutomatically = false}) async {}

  @override
  Future<bool> setAlarm({
    required int alarmId,
    required DateTime fireAtLocal,
    required String title,
    required String body,
    required ReminderAlarmPayload payload,
    String? assetAudioPath,
  }) async {
    scheduled[alarmId] = _ScheduledAlarm(
      fireAtLocal: fireAtLocal,
      title: title,
      body: body,
      payload: payload,
    );
    return true;
  }

  @override
  Future<bool> stop(int alarmId) async {
    stopped.add(alarmId);
    scheduled.remove(alarmId);
    return true;
  }
}

class _ScheduledAlarm {
  _ScheduledAlarm({
    required this.fireAtLocal,
    required this.title,
    required this.body,
    required this.payload,
  });

  final DateTime fireAtLocal;
  final String title;
  final String body;
  final ReminderAlarmPayload payload;
}