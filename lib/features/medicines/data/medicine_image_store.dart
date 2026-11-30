import 'dart:io';

import 'package:medicine_remainder_app/services/security/prescription_image_cipher.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// App-private encrypted medicine photos (per user / medicine).
class MedicineImageStore {
  const MedicineImageStore({
    Directory? rootDirectory,
    PrescriptionImageCipher? cipher,
    this.encryptAtRest = true,
  })  : _rootDirectory = rootDirectory,
        _cipher = cipher;

  final PrescriptionImageCipher? _cipher;
  final bool encryptAtRest;
  final Directory? _rootDirectory;

  Future<PrescriptionImageCipher> _resolveCipher() async {
    return _cipher ?? await PrescriptionImageCipher.loadOrCreate();
  }

  Future<Directory> _userMedicineDir({
    required String userId,
    required String medicineId,
  }) async {
    final documents = _rootDirectory ?? await getApplicationDocumentsDirectory();
    final dir = Directory(
      p.joinAll([
        documents.path,
        'users',
        userId,
        'medicines',
        medicineId,
      ]),
    );
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Relative path persisted on [MedicationRecord.imagePath].
  Future<String> savePhoto({
    required String userId,
    required String medicineId,
    required List<int> bytes,
  }) async {
    final dir = await _userMedicineDir(userId: userId, medicineId: medicineId);
    final file = File(p.join(dir.path, 'photo.enc'));
    final payload = encryptAtRest
        ? await _resolveCipher().then((c) => c.encryptBytes(bytes))
        : bytes;
    await file.writeAsBytes(payload, flush: true);
    return p.join('users', userId, 'medicines', medicineId, 'photo.enc');
  }

  Future<List<int>> readBytes({
    required String userId,
    required String relativePath,
  }) async {
    final documents = _rootDirectory ?? await getApplicationDocumentsDirectory();
    final absolutePath = p.normalize(p.join(documents.path, relativePath));
    final rootPath = p.normalize(p.join(documents.path, 'users', userId));
    if (!p.isWithin(rootPath, absolutePath)) {
      throw ArgumentError.value(relativePath, 'relativePath', 'Not under user');
    }
    final raw = await File(absolutePath).readAsBytes();
    if (!encryptAtRest) {
      return raw;
    }
    final cipher = await _resolveCipher();
    if (cipher.looksEncrypted(raw)) {
      return cipher.decryptBytes(raw);
    }
    return raw;
  }

  Future<void> deletePhoto({
    required String userId,
    required String relativePath,
  }) async {
    final documents = _rootDirectory ?? await getApplicationDocumentsDirectory();
    final absolutePath = p.normalize(p.join(documents.path, relativePath));
    final file = File(absolutePath);
    if (await file.exists()) {
      await file.delete();
    }
  }
}