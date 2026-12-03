import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_theme.dart';
import '../../domain/entities/car.dart';
import '../../domain/usecases/car_photo_usecases.dart';

/// Serverdagi mashina rasmi (token bilan yuklanadi). Yuklanguncha — bo'sh joy, bo'lmasa — rasm belgisi.
class CarPhotoImage extends StatefulWidget {
  const CarPhotoImage({super.key, required this.carId, required this.photoId, this.fit = BoxFit.cover});

  final int carId;
  final String photoId;
  final BoxFit fit;

  @override
  State<CarPhotoImage> createState() => _CarPhotoImageState();
}

class _CarPhotoImageState extends State<CarPhotoImage> {
  late Future<Uint8List?> _bytes = _load();

  Future<Uint8List?> _load() => sl<LoadCarPhotoImage>()(carId: widget.carId, photoId: widget.photoId);

  @override
  void didUpdateWidget(CarPhotoImage old) {
    super.didUpdateWidget(old);
    if (old.photoId != widget.photoId || old.carId != widget.carId) _bytes = _load();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List?>(
    future: _bytes,
    builder: (context, snap) {
      final bytes = snap.data;
      if (bytes != null) {
        return Image.memory(bytes, fit: widget.fit, gaplessPlayback: true, errorBuilder: (_, _, _) => const _Broken());
      }
      if (snap.connectionState == ConnectionState.done) return const _Broken();
      return const SizedBox.expand();
    },
  );
}

class _Broken extends StatelessWidget {
  const _Broken();

  @override
  Widget build(BuildContext context) =>
      Center(child: Icon(Icons.broken_image_outlined, color: context.colors.muted.withValues(alpha: 0.6)));
}

/// Mashina kartasi uchun: asosiy rasm (`cover_photo_id`), bo'lmasa mashina belgisi.
class CarThumbnail extends StatelessWidget {
  const CarThumbnail({super.key, required this.car, this.size = 52});

  final Car car;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final cover = car.coverPhotoId;
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: c.okBg, borderRadius: BorderRadius.circular(16)),
      child: cover.isEmpty || car.id == null
          ? Icon(Icons.directions_car_outlined, size: size * 0.54, color: c.accent)
          : CarPhotoImage(key: ValueKey(cover), carId: car.id!, photoId: cover),
    );
  }
}
