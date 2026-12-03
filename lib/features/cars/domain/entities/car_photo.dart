import 'package:equatable/equatable.dart';

/// Mashinaning serverdagi rasmi. Fayl ochiq emas — token bilan olinadi ([CarPhotoRepository.loadImage]).
class CarPhoto extends Equatable {
  const CarPhoto({required this.id, required this.carId, this.position = 0, this.createdAt});

  /// Serverdagi rasm identifikatori (UUID, satr ko'rinishida qoladi).
  final String id;
  final int carId;

  /// Tartib: eng kichigi — asosiy rasm (kartadagi kichik rasm).
  final int position;
  final DateTime? createdAt;

  @override
  List<Object?> get props => [id, carId, position, createdAt];
}
