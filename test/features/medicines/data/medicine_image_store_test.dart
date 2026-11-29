import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:medicine_remainder_app/features/medicines/data/medicine_image_store.dart';
import 'package:medicine_remainder_app/services/security/prescription_image_cipher.dart';

void main() {
  late Directory root;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('med_image_test_');
  });

  tearDown(() async {
    if (await root.exists()) {
      await root.delete(recursive: true);
    }
  });

  test('image path stays under user directory', () async {
    final cipher = await PrescriptionImageCipher.loadOrCreate(
      testKeyBytes: List<int>.generate(32, (i) => i + 3),
    );
    final store = MedicineImageStore(
      rootDirectory: root,
      cipher: cipher,
    );
    final relative = await store.savePhoto(
      userId: 'user-1',
      medicineId: 'med-1',
      bytes: [1, 2, 3],
    );
    expect(relative.replaceAll('\\', '/'), startsWith('users/user-1/medicines/med-1/'));
    final bytes = await store.readBytes(
      userId: 'user-1',
      relativePath: relative,
    );
    expect(bytes, equals([1, 2, 3]));
  });
}