import 'dart:async' show StreamSubscription, unawaited;

import 'package:alarm/model/alarm_event.dart';
import 'package:alarm/utils/alarm_set.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medicine_remainder_app/app/di/reminder_providers.dart';
import 'package:medicine_remainder_app/app/router.dart';
import 'package:medicine_remainder_app/features/reminders/domain/reminder_alarm_payload.dart';

/// Initializes alarm listeners, reconciliation, and ringing navigation.
class ReminderBootstrap extends ConsumerStatefulWidget {
  const ReminderBootstrap({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<ReminderBootstrap> createState() => _ReminderBootstrapState();
}

class _ReminderBootstrapState extends ConsumerState<ReminderBootstrap>
    with WidgetsBindingObserver {
  StreamSubscription<AlarmEvent>? _eventsSub;
  StreamSubscription<AlarmSet>? _ringingSub;
  final _openRingingAlarmIds = <int>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _bindAlarmStreams();
    WidgetsBinding.instance.addPostFrameCallback((_) => _reconcile());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_eventsSub?.cancel());
    unawaited(_ringingSub?.cancel());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_reconcile());
    }
  }

  void _bindAlarmStreams() {
    final runtime = ref.read(medicineAlarmRuntimeProvider);
    _eventsSub = runtime.events.listen((event) {
      unawaited(
        ref.read(reminderReconciliationProvider).handleAlarmEvent(event),
      );
    });
    _ringingSub = runtime.ringing.listen((ringing) {
      for (final alarm in ringing.alarms) {
        final payload = ReminderAlarmPayload.tryDecode(alarm.payload);
        if (payload == null) {
          continue;
        }
        _openRinging(alarm.id, payload);
      }
    });
  }

  Future<void> _reconcile() async {
    await ref.read(reminderReconciliationProvider).reconcileAll();
  }

  void _openRinging(int alarmId, ReminderAlarmPayload payload) {
    if (_openRingingAlarmIds.contains(alarmId)) {
      return;
    }
    _openRingingAlarmIds.add(alarmId);
    final router = ref.read(goRouterProvider);
    router.push(
      AppRoutes.ringing,
      extra: MedicineRingingRouteArgs(
        alarmId: alarmId,
        payload: payload,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class MedicineRingingRouteArgs {
  const MedicineRingingRouteArgs({
    required this.alarmId,
    required this.payload,
  });

  final int alarmId;
  final ReminderAlarmPayload payload;
}