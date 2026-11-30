import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:medicine_remainder_app/app/app_theme.dart';

/// Branded launch splash for Dose AI.
///
/// Shows [kDoseAiLogoAsset] with title and tagline while [AppStartup] runs
/// initialization. There is no logo animation; hand-off happens when init
/// completes (or the error line is shown if init fails).
const String kDoseAiLogoAsset = 'assets/images/Logo.png';

/// Static splash with optional initialization error.
class DoseAiSplashScreen extends StatelessWidget {
  const DoseAiSplashScreen({
    super.key,
    this.error,
  });

  /// When non-null, shown below the tagline while keeping the splash visible.
  final Object? error;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final logoSide = math.min(width * 0.42, 220.0);
    final theme = buildAppTheme();
    final errorMessage = error?.toString();

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Theme(
        data: theme,
        child: Material(
          color: AppColors.background,
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  physics: const NeverScrollableScrollPhysics(),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: constraints.maxHeight),
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Image.asset(
                              kDoseAiLogoAsset,
                              width: logoSide,
                              height: logoSide,
                              fit: BoxFit.contain,
                              filterQuality: FilterQuality.medium,
                            ),
                            const SizedBox(height: 28),
                            Text(
                              'Dose AI',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.headlineMedium?.copyWith(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Your medicines, remembered.',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: AppColors.onSurfaceVariant,
                              ),
                            ),
                            if (errorMessage != null) ...[
                              const SizedBox(height: 24),
                              Text(
                                errorMessage,
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.error,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}