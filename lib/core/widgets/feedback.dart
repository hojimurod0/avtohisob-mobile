import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../features/sales/domain/repositories/photo_repository.dart';
import '../bloc/action_cubit.dart';
import './kit.dart';

/// [ActionState] o'zgarganda xabar ko'rsatadi va kerak bo'lsa [onSuccess] ni chaqiradi.
class ActionFeedback<B extends StateStreamable<S>, S> extends StatelessWidget {
  const ActionFeedback({super.key, required this.select, required this.child, this.onSuccess});

  final ActionState Function(S state) select;
  final void Function(BuildContext context, ActionState action)? onSuccess;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return BlocListener<B, S>(
      listenWhen: (a, b) => select(a).id != select(b).id,
      listener: (context, state) {
        final action = select(state);
        final messenger = ScaffoldMessenger.of(context);
        // Bo'sh xabar: foydalanuvchi o'zi bekor qilgan (masalan, rasm olmadi) — hech narsa ko'rsatilmaydi.
        if (action.status == ActionStatus.failure && (action.message ?? '').isNotEmpty) {
          showMessage(messenger, action.message!, error: true);
        } else if (action.status == ActionStatus.success) {
          if (action.message != null) showMessage(messenger, action.message!);
          onSuccess?.call(context, action);
        }
      },
      child: child,
    );
  }
}

/// Rasm manbasini tanlash: kamera yoki galereya.
Future<PhotoSource?> askPhotoSource(BuildContext context) {
  return showModalBottomSheet<PhotoSource>(
    context: context,
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            BigButton(
              label: 'Kamera',
              icon: Icons.photo_camera_outlined,
              dark: true,
              onPressed: () => Navigator.pop(context, PhotoSource.camera),
            ),
            const SizedBox(height: 12),
            BigButton(
              label: 'Galereya',
              icon: Icons.photo_library_outlined,
              outline: true,
              onPressed: () => Navigator.pop(context, PhotoSource.gallery),
            ),
          ],
        ),
      ),
    ),
  );
}
