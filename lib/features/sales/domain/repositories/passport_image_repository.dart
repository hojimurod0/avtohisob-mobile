import 'dart:typed_data';

/// Serverdagi pasport rasmlari (mashina sotuvchisi va xaridor). Rasm ochiq emas — token bilan olinadi.
abstract interface class PassportImageRepository {
  /// Kesh tozalanganda signal beradi (UI rasmlarni qayta yuklaydi).
  Stream<void> get changes;

  /// Keshning joriy versiyasi.
  int get version;

  /// [path] — serverdagi manzil (`/sales/…/passport-photo`, `/uploads/…` yoki to'liq URL).
  /// Rasm yo'q (404), internet yo'q yoki manzil serverniki bo'lmasa — `null`.
  Future<Uint8List?> load(String path);

  /// Rasm almashtirilgandan keyin: eski nusxalar tashlanadi va keyingi so'rov yangisini oladi.
  void clear();
}
