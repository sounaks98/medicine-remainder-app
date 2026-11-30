import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:medicine_remainder_app/app/di/providers.dart';
import 'package:medicine_remainder_app/features/prescription/application/prescription_flow_state.dart';
import 'package:medicine_remainder_app/features/users/application/active_user_controller.dart';
import 'package:medicine_remainder_app/app/router.dart';
import 'package:medicine_remainder_app/features/prescription/presentation/prescription_review_screen.dart';
import 'package:medicine_remainder_app/features/prescription/presentation/prescription_stored_image.dart';
import 'package:medicine_remainder_app/services/ocr/ocr_result.dart';
import 'package:medicine_remainder_app/services/ocr/prescription_image_verifier.dart';
import 'package:medicine_remainder_app/shared/models/prescription_likelihood.dart';

/// First step after capture: is this image a prescription? (rules now, VLM later).
class DocumentVerifyScreen extends ConsumerStatefulWidget {
  const DocumentVerifyScreen({
    super.key,
    required this.imagePath,
    this.imagePreview,
  });

  final String imagePath;
  final Widget? imagePreview;

  @override
  ConsumerState<DocumentVerifyScreen> createState() =>
      _DocumentVerifyScreenState();
}

class _DocumentVerifyScreenState extends ConsumerState<DocumentVerifyScreen> {
  OcrResult? _ocr;
  PrescriptionVerificationResult? _verification;
  String? _error;
  bool _checking = true;
  bool _extracting = false;
  String? _extractionStage;

  @override
  void initState() {
    super.initState();
    _runVerification();
  }

  Future<void> _runVerification() async {
    setState(() {
      _checking = true;
      _error = null;
    });
    try {
      final check = await ref
          .read(prescriptionExtractionPipelineProvider)
          .checkDocument(imagePath: widget.imagePath);
      if (!mounted) {
        return;
      }
      setState(() {
        _ocr = check.ocr;
        _verification = check.verification;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() => _error = 'We couldn’t check this photo. Please try again.');
    } finally {
      if (mounted) {
        setState(() => _checking = false);
      }
    }
  }

  Future<void> _continueToExtraction() async {
    if (_ocr == null) {
      return;
    }
    setState(() {
      _extracting = true;
      _extractionStage = 'Reading your prescription…';
    });
    try {
      final bundle = await ref
          .read(prescriptionExtractionPipelineProvider)
          .extractUnified(
            imagePath: widget.imagePath,
            cachedOcr: _ocr!,
            onProgress: (stage) {
              if (!mounted) return;
              setState(() => _extractionStage = stage);
            },
          );
      if (!mounted) {
        return;
      }
      final userId = ref.read(activeUserIdProvider);
      if (userId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Select a profile before reviewing.')),
        );
        return;
      }
      ref.read(prescriptionFlowProvider.notifier).setReviewSession(
            imagePath: widget.imagePath,
            bundle: bundle,
            userId: userId,
          );
      await context.push(
        AppRoutes.prescriptionReview,
        extra: PrescriptionReviewRouteArgs(
          imagePath: widget.imagePath,
          bundle: bundle,
          userId: userId,
        ),
      );
    } catch (_) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'We couldn’t read this prescription. Try a clearer photo.',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _extracting = false;
          _extractionStage = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final verification = _verification;

    return Scaffold(
      appBar: AppBar(title: const Text('Check prescription')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Step 1 of 2 — We’ll make sure your phone can read prescriptions, '
            'then look at your photo.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 160,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: widget.imagePreview ??
                  PrescriptionStoredImage(
                    path: widget.imagePath,
                    fit: BoxFit.contain,
                  ),
            ),
          ),
          const SizedBox(height: 16),
          if (_checking)
            const Center(child: CircularProgressIndicator())
          else if (_error != null)
            Text(_error!, style: TextStyle(color: theme.colorScheme.error))
          else if (verification != null) ...[
            _LikelihoodBanner(result: verification),
            const SizedBox(height: 12),
            Text(verification.summary, style: theme.textTheme.bodyLarge),
            if (verification.signals.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text('What we noticed', style: theme.textTheme.titleSmall),
              const SizedBox(height: 4),
              ...verification.signals.map(
                (signal) => ListTile(
                  dense: true,
                  leading: const Icon(Icons.check_circle_outline, size: 20),
                  title: Text(signal),
                ),
              ),
            ],
            const SizedBox(height: 24),
            if (verification.likelihood == PrescriptionLikelihood.unlikely)
              FilledButton.icon(
                onPressed: () => context.pop(),
                icon: const Icon(Icons.photo_camera_outlined),
                label: const Text('Choose another image'),
              )
            else ...[
              if (_extracting && _extractionStage != null) ...[
                Text(_extractionStage!, style: theme.textTheme.bodySmall),
                const SizedBox(height: 8),
              ],
              FilledButton.icon(
                onPressed: _extracting ? null : _continueToExtraction,
                icon: _extracting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.arrow_forward),
                label: Text(
                  _extracting
                      ? (_extractionStage ?? 'Reading your prescription…')
                      : 'Continue to review',
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _LikelihoodBanner extends StatelessWidget {
  const _LikelihoodBanner({required this.result});

  final PrescriptionVerificationResult result;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (Color bg, String label) = switch (result.likelihood) {
      PrescriptionLikelihood.likely => (
          theme.colorScheme.primaryContainer,
          'Likely prescription',
        ),
      PrescriptionLikelihood.uncertain => (
          theme.colorScheme.tertiaryContainer,
          'Uncertain — verify',
        ),
      PrescriptionLikelihood.unlikely => (
          theme.colorScheme.errorContainer,
          'Unlikely prescription',
        ),
    };

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
            const Icon(Icons.description_outlined),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.titleSmall,
            ),
          ),
        ],
      ),
    );
  }
}

class DocumentVerifyRouteArgs {
  const DocumentVerifyRouteArgs({required this.imagePath});

  final String imagePath;
}
