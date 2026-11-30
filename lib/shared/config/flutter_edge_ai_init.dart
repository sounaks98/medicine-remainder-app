import 'package:flutter_edge_ai/flutter_edge_ai.dart';
import 'package:flutter_edge_ai_litertlm/flutter_edge_ai_litertlm.dart';

import 'package:medicine_remainder_app/shared/config/huggingface_token.dart';

bool _flutterEdgeAiReady = false;

/// Initializes the Flutter Edge AI plugin (dev spike / HF download path only).
///
/// Production prescription extraction uses the Android [GemmaPlatformChannel]
/// stack; it must not run this at app launch to avoid extra RAM and LiteRT
/// contention on low-memory devices.
Future<void> ensureFlutterEdgeAiInitialized({String? huggingFaceToken}) async {
  if (_flutterEdgeAiReady) return;
  await FlutterEdgeAi.initialize(
    inferenceEngines: const [LiteRtLmEngine()],
    huggingFaceToken: huggingFaceToken ?? resolveHuggingFaceToken(),
  );
  _flutterEdgeAiReady = true;
}