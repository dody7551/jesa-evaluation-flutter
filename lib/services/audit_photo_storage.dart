import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

/// Copie les fichiers choisis / pris en photo vers un dossier stable ([getApplicationDocumentsDirectory]).
abstract final class AuditPhotoStorage {
  static const _subDir = 'audit_question_photos';

  /// Copie [picked] dans le stockage app ; retourne le chemin absolu du fichier copié ou `null`.
  static Future<String?> persistPickedFile(XFile picked, int questionId) async {
    try {
      final base = await getApplicationDocumentsDirectory();
      final sub = Directory('${base.path}${Platform.pathSeparator}$_subDir');
      if (!await sub.exists()) {
        await sub.create(recursive: true);
      }
      final ext = _extensionFromPath(picked.path);
      final name =
          '${questionId}_${DateTime.now().millisecondsSinceEpoch}$ext';
      final destPath = '${sub.path}${Platform.pathSeparator}$name';
      final bytes = await picked.readAsBytes();
      await File(destPath).writeAsBytes(bytes, flush: true);
      return destPath;
    } catch (e) {
      debugPrint('[AuditPhotoStorage] persistPickedFile error: $e');
      return null;
    }
  }

  static String _extensionFromPath(String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.png')) return '.png';
    if (lower.endsWith('.webp')) return '.webp';
    if (lower.endsWith('.heic')) return '.heic';
    return '.jpg';
  }

  static Future<void> deleteFileIfExists(String path) async {
    try {
      final f = File(path);
      if (await f.exists()) await f.delete();
    } catch (e) {
      debugPrint('[AuditPhotoStorage] deleteFileIfExists: $e');
    }
  }
}
