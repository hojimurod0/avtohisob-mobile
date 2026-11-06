import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../core/theme/app_theme.dart';
import '../features/cars/presentation/bloc/inventory_bloc.dart';
import '../features/notifications/presentation/bloc/notifications_cubit.dart';
import '../features/sales/presentation/bloc/sales_bloc.dart';

/// Foydalanuvchi ekranni pastga tortib yangilayotganda true: ro'yxat va kartalar shu paytda shimmer bo'ladi.
/// Orqa fondagi avtomatik yangilanishlar (to'lovdan keyin va h.k.) bunga ta'sir qilmaydi — ekran "sakramaydi".
final appRefreshing = ValueNotifier<bool>(false);

/// Hamma ma'lumotni qayta yuklaydi (mashinalar, sotuvlar va to'lovlar, bildirishnomalar).
/// Yuklash tugaguncha kutadi — "pastga tortib yangilash" aylanasi shunda yo'qoladi.
Future<void> refreshAppData(BuildContext context, {Future<void> Function()? extra}) async {
  final cars = Completer<void>();
  final sales = Completer<void>();
  context.read<InventoryBloc>().add(InventoryRefreshed(done: cars));
  context.read<SalesBloc>().add(SalesRefreshed(done: sales));
  final notifications = context.read<NotificationsCubit>().load(silent: true);
  appRefreshing.value = true;
  try {
    await Future.wait([
      cars.future,
      sales.future,
      notifications,
      if (extra != null) extra(),
      // Juda tez javobda shimmer "miltillab" qolmasligi uchun eng kamida shuncha ko'rinadi.
      Future<void>.delayed(const Duration(milliseconds: 600)),
    ]).timeout(const Duration(seconds: 25), onTimeout: () => const []);
  } finally {
    appRefreshing.value = false;
  }
}

/// Yangilanayotgan qism: yuklanayotganda (yoki pastga tortib yangilanayotganda) [skeleton], aks holda [child].
class RefreshSkeleton extends StatelessWidget {
  const RefreshSkeleton({super.key, required this.skeleton, required this.child, this.loading = false});

  final Widget skeleton;
  final Widget child;

  /// Birinchi yuklanish (ma'lumot hali yo'q).
  final bool loading;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: appRefreshing,
    builder: (_, refreshing, _) => AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      child: (loading || refreshing)
          ? KeyedSubtree(key: const ValueKey('skeleton'), child: skeleton)
          : KeyedSubtree(key: const ValueKey('content'), child: child),
    ),
  );
}

/// Ekranni yuqoridan pastga tortganda ma'lumotlarni yangilaydi.
/// [onRefresh] berilsa — qo'shimcha yuklash (masalan, server hisoboti) ham kutiladi.
class AppRefresh extends StatelessWidget {
  const AppRefresh({super.key, required this.child, this.onRefresh});

  final Widget child;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return RefreshIndicator(
      color: c.accent,
      backgroundColor: c.card,
      displacement: 56,
      onRefresh: () => refreshAppData(context, extra: onRefresh),
      child: child,
    );
  }
}
