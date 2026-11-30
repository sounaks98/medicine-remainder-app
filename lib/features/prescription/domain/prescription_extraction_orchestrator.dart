import 'dart:convert';

import 'package:medicine_remainder_app/features/medicines/domain/medication_draft.dart';

import 'package:medicine_remainder_app/features/prescription/domain/prescription_extraction_pipeline.dart';

import 'package:medicine_remainder_app/features/prescription/domain/prescription_ehr_draft.dart';

import 'package:medicine_remainder_app/features/prescription/domain/prescription_review_bundle.dart';

import 'package:medicine_remainder_app/services/inference/gemma/gemma_prescription_mapper.dart';

import 'package:medicine_remainder_app/services/inference/gemma_extraction_service.dart';

import 'package:medicine_remainder_app/services/inference/medication_extraction_service.dart';

import 'package:medicine_remainder_app/services/ocr/ocr_result.dart';

import 'package:medicine_remainder_app/services/ocr/prescription_image_verifier.dart';

import 'package:medicine_remainder_app/shared/models/prescription_likelihood.dart';

/// Runs the prescription scan flow using on-device vision (photo in, draft rows out).

class PrescriptionExtractionOrchestrator
    implements PrescriptionExtractionPipeline {
  PrescriptionExtractionOrchestrator({
    GemmaExtractionService? gemmaExtractor,

    GemmaPrescriptionMapper? gemmaMapper,
  }) : _gemmaExtractor = gemmaExtractor ?? GemmaExtractionService(),

       _gemmaMapper = gemmaMapper ?? GemmaPrescriptionMapper();

  final GemmaExtractionService _gemmaExtractor;

  final GemmaPrescriptionMapper _gemmaMapper;

  static const _emptyOcr = OcrResult(version: 1, fullText: '');

  @override
  Future<DocumentCheckResult> checkDocument({required String imagePath}) async {
    final capability = await _gemmaExtractor.getCapability();

    if (!capability.modelDownloaded) {
      return DocumentCheckResult(
        ocr: _emptyOcr,

        verification: PrescriptionVerificationResult(
          likelihood: PrescriptionLikelihood.unlikely,

          summary:
              'Prescription reading isn’t set up on this app install yet. '
              'Try reinstalling the latest version of the app.',

          signals: const [
            'Reading assistant not found',

            'Reinstall the app and try again',
          ],
        ),
      );
    }

    if (!capability.supportsVlm) {
      return DocumentCheckResult(
        ocr: _emptyOcr,

        verification: PrescriptionVerificationResult(
          likelihood: PrescriptionLikelihood.unlikely,

          summary: 'This phone can’t run prescription reading right now.',

          signals: const ['Device check did not pass'],
        ),
      );
    }

    return DocumentCheckResult(
      ocr: _emptyOcr,

      verification: const PrescriptionVerificationResult(
        likelihood: PrescriptionLikelihood.likely,

        summary: 'You’re good to go. We’ll read your prescription directly from the photo. Note: This will take sometime, please do not close the app.',

        signals: ['Ready to scan'],
      ),
    );
  }

  @override
  Future<PrescriptionReviewBundle> extractUnified({
    required String imagePath,

    required OcrResult cachedOcr,

    void Function(String stageLabel)? onProgress,
  }) async {
    assert(cachedOcr.version >= 1);

    final capability = await _gemmaExtractor.getCapability();

    if (!capability.supportsVlm || !capability.modelDownloaded) {
      throw StateError(
        'Prescription reading isn’t available on this device. '
        'Reinstall the app or try on a supported phone.',
      );
    }

    _gemmaExtractor.onProgress = (progress) {
      onProgress?.call(progress.label);
    };

    try {
      final gemmaDraft = await _gemmaExtractor.extract(
        ExtractionRequest(imagePath: imagePath, ocrText: ''),
      );

      if (!_gemmaHasUsableMedicines(gemmaDraft)) {
        throw StateError(
          'We couldn’t find any medicines on this photo. '
          'Try a clearer picture or a different prescription.',
        );
      }

      final ehr = _ehrFromGemmaOutput(gemmaDraft.rawModelOutput);

      return PrescriptionReviewBundle(
        verification: const PrescriptionVerificationResult(
          likelihood: PrescriptionLikelihood.likely,

          summary: 'Medicine details were read from your prescription photo.',

          signals: ['Read on your device'],
        ),

        draft: gemmaDraft,

        ehr: ehr,

        extractionMethodLabel: 'On your device',
      );
    } finally {
      _gemmaExtractor.onProgress = null;
    }
  }

  PrescriptionEhrDraft _ehrFromGemmaOutput(String? rawModelOutput) {
    if (rawModelOutput == null || rawModelOutput.isEmpty) {
      return PrescriptionEhrDraft.empty();
    }

    try {
      final decoded = jsonDecode(rawModelOutput);

      if (decoded is! Map) {
        return PrescriptionEhrDraft.empty();
      }

      return _gemmaMapper.toEhrDraft(
        Map<String, dynamic>.from(decoded.cast<String, dynamic>()),
      );
    } catch (_) {
      return PrescriptionEhrDraft.empty();
    }
  }

  static bool _gemmaHasUsableMedicines(MedicationExtractionDraft draft) {
    if (draft.medicines.isEmpty) return false;

    return draft.medicines.any(
      (medicine) =>
          medicine.name.value != null && medicine.name.value!.trim().isNotEmpty,
    );
  }
}
