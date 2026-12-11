import 'package:flutter/material.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/error/app_failure.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/kit.dart';
import '../../../sales/domain/repositories/photo_repository.dart';
import '../../domain/entities/car_photo.dart';
import '../../domain/repositories/car_photo_repository.dart';
import '../../domain/usecases/car_photo_usecases.dart';
import 'car_photo_image.dart';
import 'car_photo_viewer.dart';

export 'car_photo_image.dart' show CarPhotoImage, CarThumbnail;

/// Mashina sahifasidagi "Rasmlar" bo'limi: katta asosiy rasm, kichiklari, qo'shish va o'chirish (serverda).
/// [canAdd] false (standart; egasining qarori: rasm hech qayerda qo'shilmaydi) — faqat ko'rish: qo'shish tugmasi yo'q, rasm bo'lmasa bo'lim ko'rinmaydi.
class CarPhotosSection extends StatefulWidget {
  const CarPhotosSection({super.key, required this.carId, this.canAdd = false, this.heroTag, this.coverPhotoId = ''});

  final int carId;
  final bool canAdd;

  /// Ro'yxatdagi kichik rasm bilan bir xil teg — shundan "uchib kelgandek" ochiladi.
  final Object? heroTag;

  /// Mashinaning asosiy rasmi (`Car.coverPhotoId`, ro'yxatdagi kichik rasm). Rasmlar ro'yxati kelguncha shu rasm
  /// katta ramkada turadi — Hero sahifa ochilishi bilan darhol qo'nadi; ro'yxat kelgach u galereyada birinchi bo'ladi,
  /// shuning uchun Hero ikki uchida ham bir xil rasm ko'rinadi.
  final String coverPhotoId;

  @override
  State<CarPhotosSection> createState() => _CarPhotosSectionState();
}

class _CarPhotosSectionState extends State<CarPhotosSection> {
  List<CarPhoto>? _photos;
  bool _failed = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  /// Avval telefonda qolgan eski rasmlar serverga ko'chiriladi (bir marta), keyin ro'yxat o'qiladi.
  Future<void> _start() async {
    try {
      await sl<MoveLocalCarPhotos>()(widget.carId);
    } catch (_) {
      // Ko'chirish keyingi safar qayta uriniladi; ro'yxat baribir ko'rsatiladi.
    }
    await _load();
  }

  Future<void> _load() async {
    try {
      final list = await sl<GetCarPhotos>()(widget.carId);
      if (!mounted) return;
      setState(() {
        _photos = list;
        _failed = false;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  /// Asosiy rasm ([CarPhotosSection.coverPhotoId]) birinchi, qolganlari serverdagi tartibda.
  List<CarPhoto>? get _ordered {
    final photos = _photos;
    final cover = widget.coverPhotoId;
    if (photos == null || cover.isEmpty) return photos;
    final i = photos.indexWhere((p) => p.id == cover);
    if (i <= 0) return photos;
    return [photos[i], ...photos.take(i), ...photos.skip(i + 1)];
  }

  void _toast(String text) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _add() async {
    final source = await showModalBottomSheet<PhotoSource>(
      context: context,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Kamera'),
              onTap: () => Navigator.pop(sheet, PhotoSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Galereya'),
              onTap: () => Navigator.pop(sheet, PhotoSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final added = await sl<AddCarPhoto>()(carId: widget.carId, source: source, currentCount: _photos?.length ?? 0);
      if (added != null) await _load();
    } on AppFailure catch (e) {
      _toast(e.message);
    } catch (_) {
      _toast('Rasmni yuklab bo‘lmadi');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _view(int index) async {
    final deleted = await showDialog<CarPhoto>(
      context: context,
      barrierColor: Colors.black87,
      builder: (_) => CarPhotoViewer(photos: _ordered ?? const [], initial: index),
    );
    if (deleted == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await sl<DeleteCarPhoto>()(carId: widget.carId, photoId: deleted.id);
      await _load();
    } on AppFailure catch (e) {
      _toast(e.message);
    } catch (_) {
      _toast('Rasmni o‘chirib bo‘lmadi');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final photos = _ordered;
    final count = photos?.length ?? 0;
    // Ro'yxat hali kelmagan, lekin asosiy rasm ma'lum — katta ramkada shu rasm (Hero shu yerga qo'nadi).
    final pendingCover = photos == null && widget.coverPhotoId.isNotEmpty;
    // Faqat ko'rish rejimi: rasm yo'q (yoki hali o'qilmagan) — bo'sh joy ham, "qo'shing" chaqirig'i ham chiqmaydi.
    if (!widget.canAdd && count == 0 && !pendingCover) return const SizedBox.shrink();
    return Panel(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: SectionTitle(count > 0 ? 'Rasmlar · $count ta' : 'Rasmlar', size: 16)),
              if (_busy) const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
              if (widget.canAdd && count > 0 && count < CarPhotoRepository.maxPhotos)
                TextButton.icon(
                  onPressed: _busy ? null : _add,
                  icon: const Icon(Icons.add_a_photo_outlined, size: 18),
                  label: const Text('Qo‘shish'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          // Galereya ikkala holatda ham shu joyda turadi — ro'yxat kelganda asosiy rasm qayta yuklanmaydi.
          if (pendingCover) ...[
            _PhotoGallery(carId: widget.carId, mainPhotoId: widget.coverPhotoId, heroTag: widget.heroTag),
            if (_failed) _LoadFailed(onRetry: _load),
          ] else if (photos == null && _failed)
            _LoadFailed(onRetry: _load)
          else if (photos == null)
            const SizedBox(height: 90)
          else if (photos.isEmpty)
            _EmptyPhotos(onAdd: _busy ? null : _add)
          else
            _PhotoGallery(
              carId: widget.carId,
              mainPhotoId: photos.first.id,
              others: photos.sublist(1),
              onOpen: _view,
              heroTag: widget.heroTag,
            ),
        ],
      ),
    );
  }
}

class _LoadFailed extends StatelessWidget {
  const _LoadFailed({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text('Rasmlarni yuklab bo‘lmadi', style: TextStyle(fontSize: 13, color: context.colors.muted)),
      ),
      TextButton(onPressed: onRetry, child: const Text('Qayta urinish')),
    ],
  );
}

class _EmptyPhotos extends StatelessWidget {
  const _EmptyPhotos({required this.onAdd});

  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      onTap: onAdd,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 14),
        decoration: BoxDecoration(
          border: Border.all(color: c.line, width: 1.5),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            Icon(Icons.photo_camera_outlined, size: 30, color: c.accent),
            const SizedBox(height: 6),
            Text(
              'Mashina rasmini qo‘shing',
              style: TextStyle(fontWeight: FontWeight.w700, color: c.ink),
            ),
            const SizedBox(height: 2),
            Text(
              'Oldi, orqasi, salon — eng ko‘pi bilan ${CarPhotoRepository.maxPhotos} ta',
              style: TextStyle(fontSize: 12.5, color: c.muted),
            ),
          ],
        ),
      ),
    );
  }
}

/// Katta asosiy rasm va pastida kichiklari. [onOpen] null — ro'yxat hali kelmagan: faqat asosiy rasm, bosilmaydi.
class _PhotoGallery extends StatelessWidget {
  const _PhotoGallery({required this.carId, required this.mainPhotoId, this.others = const [], this.onOpen, this.heroTag});

  final int carId;
  final String mainPhotoId;
  final List<CarPhoto> others;

  /// Rasm tartib raqami bilan: 0 — asosiy, 1.. — [others].
  final ValueChanged<int>? onOpen;
  final Object? heroTag;

  @override
  Widget build(BuildContext context) {
    final mainPhoto = CarPhotoImage(key: ValueKey(mainPhotoId), carId: carId, photoId: mainPhotoId);
    final open = onOpen;
    return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GestureDetector(
        onTap: open == null ? null : () => open(0),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: AspectRatio(
            aspectRatio: 16 / 10,
            child: Stack(
              fit: StackFit.expand,
              children: [
                heroTag == null ? mainPhoto : Hero(tag: heroTag!, child: mainPhoto),
                Positioned(
                  left: 8,
                  top: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(99)),
                    child: const Text(
                      'Asosiy',
                      style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      if (others.isNotEmpty) ...[
        const SizedBox(height: 8),
        SizedBox(
          height: 70,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: others.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (_, i) {
              final photo = others[i];
              return GestureDetector(
                onTap: open == null ? null : () => open(i + 1),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    width: 94,
                    child: CarPhotoImage(key: ValueKey(photo.id), carId: carId, photoId: photo.id),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    ],
  );
  }
}
