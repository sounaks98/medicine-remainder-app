import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:medicine_remainder_app/app/app.dart';
import 'package:medicine_remainder_app/app/di/database_providers.dart';
import 'package:medicine_remainder_app/app/di/reminder_providers.dart';
import 'package:medicine_remainder_app/app/di/user_providers.dart';
import 'package:medicine_remainder_app/app/splash/dose_ai_splash_screen.dart';
import 'package:medicine_remainder_app/data/database/app_database.dart';
import 'package:medicine_remainder_app/features/reminders/data/medicine_alarm_runtime.dart';
import 'package:medicine_remainder_app/features/reminders/data/notification_scheduler.dart';
import 'package:medicine_remainder_app/features/reminders/data/reminder_timezone.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Widget tree passed to [AppStartup.appBuilder] after init and splash gate.
@immutable
class AppStartupData {
  const AppStartupData(this.root);

  final Widget root;
}

/// Runs [DoseAiSplashScreen] in parallel with [initialize]; transitions to
/// [appBuilder] when [initialize] completes without error.
class AppStartup extends StatefulWidget {
  const AppStartup({
    required this.initialize,
    required this.appBuilder,
    super.key,
  });

  final Future<AppStartupData> Function() initialize;
  final Widget Function(AppStartupData data) appBuilder;

  @override
  State<AppStartup> createState() => AppStartupState();
}

class AppStartupState extends State<AppStartup> {
  AppStartupData? _data;
  Object? _error;
  bool _showApp = false;

  @override
  void initState() {
    super.initState();
    _runInitialize();
  }

  Future<void> _runInitialize() async {
    try {
      final data = await widget.initialize();
      if (!mounted) return;
      setState(() => _data = data);
      _tryHandOff();
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack),
      );
      if (!mounted) return;
      setState(() => _error = error);
    }
  }

  void _tryHandOff() {
    if (_showApp || _error != null) return;
    if (_data == null) return;
    setState(() => _showApp = true);
  }

  @override
  Widget build(BuildContext context) {
    if (_showApp && _data != null) {
      return AnimatedSwitcher(
        duration: const Duration(milliseconds: 280),
        switchInCurve: Curves.easeOut,
        child: KeyedSubtree(
          key: const ValueKey('app'),
          child: widget.appBuilder(_data!),
        ),
      );
    }

    return KeyedSubtree(
      key: const ValueKey('splash'),
      child: DoseAiSplashScreen(error: _error),
    );
  }
}

/// Production initialization previously in [main].
Future<AppStartupData> bootstrapMedicineReminderApp() async {
  await configureReminderLocalTimezone();
  final notificationScheduler = await NotificationScheduler.create();
  final alarmRuntime = PluginMedicineAlarmRuntime();
  await alarmRuntime.init(acknowledgeEventsAutomatically: false);

  final prefs = await SharedPreferences.getInstance();
  final dir = await getApplicationDocumentsDirectory();
  final dbPath = p.join(dir.path, 'medicine_reminder.db');
  final db = await AppDatabase.openDefault(filePath: dbPath);

  return AppStartupData(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        appDatabaseProvider.overrideWithValue(db),
        notificationSchedulerProvider.overrideWithValue(notificationScheduler),
        medicineAlarmRuntimeProvider.overrideWithValue(alarmRuntime),
      ],
      child: const MedicineReminderApp(),
    ),
  );
}

/// Default [AppStartup.appBuilder] for release (identity).
Widget buildMedicineReminderScope(AppStartupData data) => data.root;