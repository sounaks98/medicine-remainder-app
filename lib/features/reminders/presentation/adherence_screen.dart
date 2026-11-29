import 'package:flutter/material.dart';

class AdherenceScreen extends StatelessWidget {
  const AdherenceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Adherence')),
      body: const Center(
        child: Text('Here you’ll see medicines you took or skipped.'),
      ),
    );
  }
}
