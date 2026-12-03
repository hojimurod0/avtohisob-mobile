import 'package:avtohisob/core/error/app_failure.dart';
import 'package:avtohisob/core/utils/photo_source.dart';
import 'package:avtohisob/features/sales/data/repositories/device_photo_repository.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';

/// Ruxsat rad etilgan yoki tanlash bekor qilingan holatni taqlid qiladi.
class _Picker extends ImagePicker {
  _Picker({this.error});

  final Object? error;

  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) async {
    if (error != null) throw error!;
    return null;
  }
}

void main() {
  test('Tanlash bekor qilinsa — null, xato yo‘q', () async {
    expect(await DevicePhotoRepository(picker: _Picker()).pick(PhotoSource.gallery), isNull);
  });

  test('Kameraga ruxsat berilmasa — sozlamalarga yo‘naltiruvchi xabar', () async {
    final repo = DevicePhotoRepository(
      picker: _Picker(error: PlatformException(code: 'camera_access_denied')),
    );
    await expectLater(
      repo.pick(PhotoSource.camera),
      throwsA(isA<AppFailure>().having((e) => e.message, 'message', startsWith('Kameraga ruxsat berilmagan'))),
    );
  });

  test('Galereyaga ruxsat berilmasa — galereya haqida xabar', () async {
    final repo = DevicePhotoRepository(
      picker: _Picker(error: PlatformException(code: 'photo_access_denied')),
    );
    await expectLater(
      repo.pick(PhotoSource.gallery),
      throwsA(isA<AppFailure>().having((e) => e.message, 'message', startsWith('Galereyaga ruxsat berilmagan'))),
    );
  });

  test('Boshqa platforma xatosi — umumiy xabar', () async {
    final repo = DevicePhotoRepository(
      picker: _Picker(error: PlatformException(code: 'no_available_camera')),
    );
    await expectLater(
      repo.pick(PhotoSource.camera),
      throwsA(isA<AppFailure>().having((e) => e.message, 'message', 'Rasmni olib bo‘lmadi')),
    );
  });
}
