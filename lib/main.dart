import 'package:flutter/material.dart';

import 'package:medicine_remainder_app/app/app_startup.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    AppStartup(
      initialize: bootstrapMedicineReminderApp,
      appBuilder: buildMedicineReminderScope,
    ),
  );
}