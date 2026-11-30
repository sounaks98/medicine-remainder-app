import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:medicine_remainder_app/app/di/providers.dart';
import 'package:medicine_remainder_app/services/inference/gemma3n_litert_service.dart';
import 'package:medicine_remainder_app/services/inference/inference_result.dart';
import 'package:medicine_remainder_app/shared/platform/device_abi.dart';

/// Development-only Gemma 3n LiteRT-LM feasibility UI (not a medication workflow).
class ModelSpikeScreen extends ConsumerStatefulWidget {
  const ModelSpikeScreen({super.key});

  @override
  ConsumerState<ModelSpikeScreen> createState() => _ModelSpikeScreenState();
}

class _ModelSpikeScreenState extends ConsumerState<ModelSpikeScreen> {
  String? _imagePath;
  String _output = '';
  int _downloadPercent = 0;
  InferenceResult? _lastResult;
  final _picker = ImagePicker();

  @override
  Widget build(BuildContext context) {
    if (!kDebugMode) {
      return const Scaffold(
        body: Center(child: Text('This screen is only available in developer builds.')),
      );
    }

    final service = ref.watch(gemma3nLitertServiceProvider);
    return ListenableBuilder(
      listenable: service,
      builder: (context, _) {
        final state = service.state;
        final litertOk = deviceSupportsLitertLm;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Developer test'),
          ),
          body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'For developers: test whether this device can read a prescription photo.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          if (!litertOk)
            Card(
              color: Theme.of(context).colorScheme.errorContainer,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  'This phone type can’t run the prescription reader test.\n'
                  'Try a recent Android phone, or an emulator set up for ARM.',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onErrorContainer,
                  ),
                ),
              ),
            ),
          Text('State: $state'),
          if (service.lastError != null)
            Text(
              service.lastError!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          if (state == Gemma3nServiceState.loading)
            LinearProgressIndicator(
              value: _downloadPercent > 0 ? _downloadPercent / 100 : null,
            ),
          if (state == Gemma3nServiceState.loading && _downloadPercent >= 100)
            const Text(
              'First load can take a few minutes…',
              style: TextStyle(fontSize: 12),
            ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton(
                onPressed: !litertOk ||
                        state == Gemma3nServiceState.loading ||
                        state == Gemma3nServiceState.running
                    ? null
                    : () => _loadModel(service),
                child: const Text('Prepare reader'),
              ),
              OutlinedButton(
                onPressed: state == Gemma3nServiceState.loading
                    ? service.cancelDownload
                    : null,
                child: const Text('Cancel download'),
              ),
              OutlinedButton(
                onPressed: _pickImage,
                child: const Text('Pick test image'),
              ),
              FilledButton.tonal(
                onPressed: _imagePath == null ||
                        state == Gemma3nServiceState.running ||
                        state != Gemma3nServiceState.ready
                    ? null
                    : () => _runInference(service),
                child: const Text('Try a test photo'),
              ),
              OutlinedButton(
                onPressed: state == Gemma3nServiceState.running
                    ? () => service.cancelInference()
                    : null,
                child: const Text('Cancel'),
              ),
            ],
          ),
          if (_imagePath != null) ...[
            const SizedBox(height: 16),
            Text('Image: $_imagePath', style: Theme.of(context).textTheme.labelSmall),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.file(
                File(_imagePath!),
                height: 160,
                fit: BoxFit.contain,
              ),
            ),
          ],
          const SizedBox(height: 16),
          if (_lastResult != null) _MetricsCard(result: _lastResult!),
          const SizedBox(height: 8),
          SelectableText(_output.isEmpty ? '(no output yet)' : _output),
            ],
          ),
        );
      },
    );
  }

  Future<void> _loadModel(Gemma3nLitertService service) async {
    setState(() => _downloadPercent = 0);
    await service.loadModel(
      onProgress: (p) => setState(() => _downloadPercent = p),
    );
  }

  Future<void> _pickImage() async {
    final file = await _picker.pickImage(source: ImageSource.gallery);
    if (file != null) {
      setState(() => _imagePath = file.path);
    }
  }

  Future<void> _runInference(Gemma3nLitertService service) async {
    final path = _imagePath;
    if (path == null) return;
    setState(() {
      _output = '';
      _lastResult = null;
    });
    final result = await service.analyzeImage(
      imagePath: path,
      onPartial: (t) => setState(() => _output += t),
    );
    setState(() {
      _lastResult = result;
      if (result.text != null && _output.isEmpty) {
        _output = result.text!;
      }
    });
  }
}

class _MetricsCard extends StatelessWidget {
  const _MetricsCard({required this.result});
  final InferenceResult result;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              result.isSuccess ? 'Test finished successfully.' : 'Test did not succeed.',
            ),
            if (result.inferenceDuration != null)
              Text(
                'Finished in about '
                '${(result.inferenceDuration!.inMilliseconds / 1000).round()} seconds.',
              ),
            if (result.tokensApprox != null)
              Text('About ${result.tokensApprox} words read.'),
            if (result.errorMessage != null)
              Text(
                result.errorMessage!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
      ),
    );
  }
}
