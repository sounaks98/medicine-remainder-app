import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:medicine_remainder_app/app/di/providers.dart';
import 'package:medicine_remainder_app/app/di/reminder_providers.dart';
import 'package:medicine_remainder_app/app/di/user_providers.dart';
import 'package:medicine_remainder_app/features/medicines/domain/medication_record.dart';
import 'package:medicine_remainder_app/features/reminders/data/reminder_bootstrap.dart';
import 'package:medicine_remainder_app/features/reminders/domain/medication_reminder_schedule.dart';
import 'package:medicine_remainder_app/features/reminders/domain/reminder_alarm_payload.dart';

class MedicineRingingScreen extends ConsumerStatefulWidget {
  const MedicineRingingScreen({
    super.key,
    required this.alarmId,
    required this.payload,
  });

  final int alarmId;
  final ReminderAlarmPayload payload;

  @override
  ConsumerState<MedicineRingingScreen> createState() =>
      _MedicineRingingScreenState();
}

class _MedicineRingingScreenState extends ConsumerState<MedicineRingingScreen> {
  MedicationRecord? _medicine;
  String? _displayName;
  Uint8List? _photoBytes;
  bool _loading = true;
  bool _acting = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final payload = widget.payload;
    final medicineRepo = ref.read(medicineRepositoryProvider);
    final medicines = await medicineRepo.listConfirmed(userId: payload.userId);
    MedicationRecord? medicine;
    for (final row in medicines) {
      if (row.id == payload.medicineId) {
        medicine = row;
        break;
      }
    }
    final user = await ref.read(userRepositoryProvider).getUser(payload.userId);
    Uint8List? photoBytes;
    if (medicine?.imagePath != null && medicine!.imagePath!.isNotEmpty) {
      try {
        final raw = await ref.read(medicineImageStoreProvider).readBytes(
              userId: payload.userId,
              relativePath: medicine.imagePath!,
            );
        photoBytes = Uint8List.fromList(raw);
      } on Object {
        photoBytes = null;
      }
    }
    setState(() {
      _medicine = medicine;
      _displayName = user?.displayName ?? 'Profile';
      _photoBytes = photoBytes;
      _loading = false;
    });
  }

  Future<void> _taken() async {
    if (_acting) {
      return;
    }
    setState(() => _acting = true);
    try {
      await ref
          .read(medicineRingingActionsProvider)
          .markTaken(widget.payload);
      if (mounted) {
        context.pop();
      }
    } finally {
      if (mounted) {
        setState(() => _acting = false);
      }
    }
  }

  Future<void> _dismiss() async {
    if (_acting) {
      return;
    }
    setState(() => _acting = true);
    try {
      await ref
          .read(medicineRingingActionsProvider)
          .markDismissed(widget.payload);
      if (mounted) {
        context.pop();
      }
    } finally {
      if (mounted) {
        setState(() => _acting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final payload = widget.payload;
    final medicine = _medicine;
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Medicine reminder',
                      style: theme.textTheme.headlineSmall,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _displayName ?? 'Profile',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: theme.colorScheme.primary,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    if (_photoBytes != null)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.memory(
                          _photoBytes!,
                          height: 160,
                          fit: BoxFit.cover,
                        ),
                      )
                    else
                      Icon(
                        Icons.medication_outlined,
                        size: 96,
                        color: theme.colorScheme.outline,
                      ),
                    const SizedBox(height: 24),
                    Text(
                      medicine?.name.isNotEmpty == true
                          ? medicine!.name
                          : 'Medicine',
                      style: theme.textTheme.headlineMedium,
                      textAlign: TextAlign.center,
                    ),
                    if (medicine != null) ...[
                      if (medicine.doseInstructions.isNotEmpty)
                        Text(
                          medicine.doseInstructions,
                          textAlign: TextAlign.center,
                        ),
                      const SizedBox(height: 8),
                      Text(
                        _scheduleContext(medicine),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Text(
                      _formatLocalTime(payload.scheduledAt),
                      style: theme.textTheme.titleLarge,
                      textAlign: TextAlign.center,
                    ),
                    const Spacer(),
                    if (medicine != null) ...[
                      FilledButton(
                        onPressed: _acting ? null : _taken,
                        child: const Text('Taken'),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton(
                        onPressed: _acting ? null : _dismiss,
                        child: const Text('Dismiss'),
                      ),
                    ] else
                      FilledButton(
                        onPressed: _acting ? null : _dismiss,
                        child: const Text('Dismiss'),
                      ),
                    const SizedBox(height: 8),
                    Text(
                      'Use the notification snooze button for a 5-minute delay.',
                      style: theme.textTheme.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  String _formatLocalTime(DateTime value) {
    final local = value.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return 'Scheduled $hh:$mm';
  }

  String _scheduleContext(MedicationRecord medicine) {
    final schedule = MedicationReminderSchedule.decodeJson(
      medicine.reminderScheduleJson,
    );
    if (schedule == null) {
      return medicine.timing.isNotEmpty ? medicine.timing : 'Dose reminder';
    }
    if (schedule.mode == ReminderScheduleMode.mealBased) {
      final mealName = switch (schedule.meal.meal) {
        MealSlot.breakfast => 'Breakfast',
        MealSlot.lunch => 'Lunch',
        MealSlot.dinner => 'Dinner',
      };
      return '$mealName dose';
    }
    return 'Every ${schedule.interval.intervalHours} hours';
  }
}

MedicineRingingScreen ringingScreenFromArgs(MedicineRingingRouteArgs args) {
  return MedicineRingingScreen(
    alarmId: args.alarmId,
    payload: args.payload,
  );
}