import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:medicine_remainder_app/app/router.dart';
import 'package:medicine_remainder_app/features/reminders/data/reminder_bootstrap.dart';

/// Root [MaterialApp] and theme with [go_router].
class MedicineReminderApp extends ConsumerWidget {
  const MedicineReminderApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(goRouterProvider);
    return MaterialApp.router(
      title: 'Medicine Reminder',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
        useMaterial3: true,
      ),
      routerConfig: router,
      builder: (context, child) {
        return ReminderBootstrap(child: child ?? const SizedBox.shrink());
      },
    );
  }
}
