import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/bloc/action_cubit.dart';
import '../../../../core/theme/app_theme.dart';
import '../../domain/repositories/passport_image_repository.dart';

/// Pasport rasmi: telefondagi fayl yoki serverdagi rasm ([PassportImageRepository] orqali, token bilan).
class PassportImage extends StatefulWidget {
  const PassportImage({super.key, required this.path, this.fit = BoxFit.cover, this.cacheWidth, this.repository});

  final String path;
  final BoxFit fit;
  final int? cacheWidth;
  final PassportImageRepository? repository;

  @override
  State<PassportImage> createState() => _PassportImageState();
}

class _PassportImageState extends State<PassportImage> {
  Future<Uint8List?>? _bytes;
  String? _loadedKey;
  PassportImageRepository? _repo;
  StreamSubscription<void>? _changesSub;

  PassportImageRepository? _resolveRepo(BuildContext context) {
    if (widget.repository != null) return widget.repository;
    try {
      return context.read<PassportImageRepository>();
    } catch (_) {
      return null;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final repo = _resolveRepo(context);
    if (!identical(repo, _repo)) {
      _changesSub?.cancel();
      _repo = repo;
      _changesSub = repo?.changes.listen((_) => _reload());
    }
  }

  @override
  void dispose() {
    _changesSub?.cancel();
    super.dispose();
  }

  void _reload() {
    if (mounted) setState(() => _loadedKey = null);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final placeholder = Center(child: Icon(Icons.badge_outlined, size: 36, color: c.icon.withValues(alpha: 0.6)));
    final path = widget.path;
    if (path.isEmpty) return placeholder;

    if (!kIsWeb && !path.startsWith('http')) {
      final file = File(path);
      if (file.existsSync()) {
        return Image.file(file, fit: widget.fit, cacheWidth: widget.cacheWidth, errorBuilder: (_, _, _) => placeholder);
      }
    }
    final repo = _repo;
    if (repo == null) return placeholder;
    final key = '$path#${repo.version}';
    if (_loadedKey != key) {
      _loadedKey = key;
      _bytes = repo.load(path);
    }
    return FutureBuilder<Uint8List?>(
      future: _bytes,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)));
        }
        final bytes = snap.data;
        if (bytes == null) return placeholder;
        return Image.memory(
          bytes,
          fit: widget.fit,
          cacheWidth: widget.cacheWidth,
          gaplessPlayback: true,
          errorBuilder: (_, _, _) => placeholder,
        );
      },
    );
  }
}

/// Rasm yuklanayotganda pasport kataklari ustida ingichka chiziq (internet sekin bo'lsa ham jarayon ko'rinadi).
class PassportUploadProgress<B extends StateStreamable<ActionState>> extends StatelessWidget {
  const PassportUploadProgress({super.key});

  @override
  Widget build(BuildContext context) {
    final busy = context.select<B, bool>((b) => b.state.isBusy);
    return AnimatedSize(
      duration: const Duration(milliseconds: 150),
      child: busy
          ? const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: ClipRRect(borderRadius: BorderRadius.all(Radius.circular(2)), child: LinearProgressIndicator(minHeight: 3)),
            )
          : const SizedBox(width: double.infinity),
    );
  }
}

/// Pasport rasmini to'liq ekranda ko'rsatadi (kattalashtirish mumkin).
Future<void> showPassportViewer(BuildContext context, String path) {
  return Navigator.of(context).push(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white, title: const Text('Pasport rasmi')),
        body: InteractiveViewer(
          maxScale: 5,
          child: Center(
            child: PassportImage(path: path, fit: BoxFit.contain),
          ),
        ),
      ),
    ),
  );
}

/// Pasportning oldi va orqa tomoni — yonma-yon ikki karta. Bo'sh tomon: "Rasmga olish";
/// olingan tomon: rasm (bosilsa kattalashadi) va "Qayta olish".
class PassportSidesRow extends StatelessWidget {
  const PassportSidesRow({
    super.key,
    required this.front,
    required this.back,
    required this.onCapture,
    this.onRemove,
    this.required = false,
  });

  final String front;
  final String back;

  /// [back] = true — orqa tomoni.
  final void Function(bool back)? onCapture;
  final void Function(bool back)? onRemove;
  final bool required;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: _SideCard(
            label: 'Old tomoni',
            path: front,
            required: required,
            onCapture: onCapture == null ? null : () => onCapture!(false),
            onRemove: onRemove == null ? null : () => onRemove!(false),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _SideCard(
            label: 'Orqa tomoni',
            path: back,
            required: required,
            onCapture: onCapture == null ? null : () => onCapture!(true),
            onRemove: onRemove == null ? null : () => onRemove!(true),
          ),
        ),
      ],
    );
  }
}

class _SideCard extends StatelessWidget {
  const _SideCard({required this.label, required this.path, required this.required, this.onCapture, this.onRemove});

  final String label;
  final String path;
  final bool required;
  final VoidCallback? onCapture;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final has = path.isNotEmpty;
    final radius = BorderRadius.circular(14);

    final body = has
        ? Stack(
            fit: StackFit.expand,
            children: [
              PassportImage(path: path, cacheWidth: 700),
              Positioned(
                left: 6,
                bottom: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(7)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.check_circle_rounded, size: 13, color: Color(0xFF4ADE80)),
                      const SizedBox(width: 4),
                      Text(
                        label,
                        style: const TextStyle(fontSize: 11.5, color: Colors.white, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              ),
              if (onCapture != null)
                Positioned(
                  right: 4,
                  top: 4,
                  child: _RoundAction(icon: Icons.photo_camera_outlined, tooltip: 'Qayta olish', onTap: onCapture!),
                ),
              if (onRemove != null)
                Positioned(
                  right: 4,
                  bottom: 4,
                  child: _RoundAction(icon: Icons.delete_outline_rounded, tooltip: 'Olib tashlash', onTap: onRemove!, danger: true),
                ),
            ],
          )
        : Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(color: c.accent.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(10)),
                child: Icon(Icons.photo_camera_rounded, color: c.accent, size: 20),
              ),
              const SizedBox(height: 6),
              Text(
                required ? '$label *' : label,
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c.ink),
              ),
              const SizedBox(height: 2),
              Text(onCapture == null ? 'Rasm yo‘q' : 'Rasmga olish', style: TextStyle(fontSize: 12, color: c.muted)),
            ],
          );

    return SizedBox(
      height: 108,
      child: Material(
        // Ixtiyoriy: bo'sh katak sokin (kulrang), e'tiborni tortmaydi.
        color: has ? c.photo : c.track,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: has ? () => showPassportViewer(context, path) : onCapture,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(color: c.line),
            ),
            child: body,
          ),
        ),
      ),
    );
  }
}

class _RoundAction extends StatelessWidget {
  const _RoundAction({required this.icon, required this.tooltip, required this.onTap, this.danger = false});

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.55),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Tooltip(
          message: tooltip,
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Icon(icon, size: 17, color: danger ? const Color(0xFFFCA5A5) : Colors.white),
          ),
        ),
      ),
    );
  }
}
