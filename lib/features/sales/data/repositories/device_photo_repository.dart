import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../../core/error/app_failure.dart';
import '../../domain/repositories/photo_repository.dart';

/// Rasmlar ilova papkasiga nusxalanadi, bazada faqat fayl yo'li saqlanadi.
class DevicePhotoRepository implements PhotoRepository {
  DevicePhotoRepository({ImagePicker? picker}) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  Future<String?> pick(PhotoSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source == PhotoSource.camera ? ImageSource.camera : ImageSource.gallery,
        // Uzun tomoni 1600 px, JPEG ~85%: 4–12 MB kamera rasmi ~200–500 KB bo'ladi (server chegarasi 8 MB).
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
      );
      if (picked == null) return null;
      final directory = Directory(p.join((await getApplicationDocumentsDirectory()).path, 'photos'));
      await directory.create(recursive: true);
      final extension = p.extension(picked.path).isEmpty ? '.jpg' : p.extension(picked.path);
      final target = p.join(directory.path, '${DateTime.now().microsecondsSinceEpoch}$extension');
      await File(picked.path).copy(target);
      return target;
    } catch (_) {
      throw const AppFailure('Rasmni olib bo‘lmadi');
    }
  }

  @override
  Future<void> delete(String path) async {
    if (path.isEmpty) return;
    try {
      final file = File(path);
      if (await file.exists()) await file.delete();
    } catch (_) {
      // Rasm o'chmasa ham asosiy amal bajarilgan bo'ladi.
    }
  }
}
