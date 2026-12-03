import 'package:flutter/material.dart';

import '../../domain/entities/car_photo.dart';
import 'car_photo_image.dart';

/// To'liq ekran ko'rish: suring, kattalashtiring; yuqorida o'chirish. O'chirilgan rasm qaytadi.
class CarPhotoViewer extends StatefulWidget {
  const CarPhotoViewer({super.key, required this.photos, required this.initial});

  final List<CarPhoto> photos;
  final int initial;

  @override
  State<CarPhotoViewer> createState() => _CarPhotoViewerState();
}

class _CarPhotoViewerState extends State<CarPhotoViewer> {
  late final PageController _controller = PageController(initialPage: widget.initial);
  late int _index = widget.initial;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Rasmni o‘chirasizmi?'),
        content: const Text('Bu rasm mashinadan olib tashlanadi.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Bekor qilish')),
          TextButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('O‘chirish')),
        ],
      ),
    );
    if (ok == true && mounted) Navigator.pop(context, widget.photos[_index]);
  }

  @override
  Widget build(BuildContext context) => Dialog.fullscreen(
    backgroundColor: Colors.black,
    child: Stack(
      children: [
        PageView.builder(
          controller: _controller,
          itemCount: widget.photos.length,
          onPageChanged: (i) => setState(() => _index = i),
          itemBuilder: (_, i) {
            final photo = widget.photos[i];
            return InteractiveViewer(
              child: Center(
                child: CarPhotoImage(carId: photo.carId, photoId: photo.id, fit: BoxFit.contain),
              ),
            );
          },
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                ),
                const Spacer(),
                Text('${_index + 1} / ${widget.photos.length}', style: const TextStyle(color: Colors.white)),
                const Spacer(),
                IconButton(
                  onPressed: _delete,
                  icon: const Icon(Icons.delete_outline_rounded, color: Colors.white),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
