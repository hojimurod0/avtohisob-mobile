import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../core/network/offline_cache.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/format.dart';
import '../features/cars/presentation/bloc/inventory_bloc.dart';
import '../features/sales/presentation/bloc/sales_bloc.dart';

/// Ma'lumot yuklanmasa ko'rinadigan banner.
class LoadErrorBanner extends StatelessWidget {
  const LoadErrorBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final inventory = context.select<InventoryBloc, ({LoadStatus status, String? error})>(
      (b) => (status: b.state.status, error: b.state.error),
    );
    final sales = context.select<SalesBloc, ({LoadStatus status, String? error})>((b) => (status: b.state.status, error: b.state.error));
    final error = inventory.status == LoadStatus.failure
        ? inventory.error
        : sales.status == LoadStatus.failure
        ? sales.error
        : null;
    final c = context.colors;
    if (error == null) return const OfflineBanner();
    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      child: SafeArea(
        bottom: false,
        child: Container(
          margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
          decoration: BoxDecoration(color: c.badBg, borderRadius: BorderRadius.circular(14)),
          child: Row(
            children: [
              Icon(Icons.cloud_off_rounded, size: 20, color: c.badInk),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  error,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.badInk),
                ),
              ),
              TextButton(
                onPressed: () {
                  context.read<InventoryBloc>().add(const InventoryRefreshed());
                  context.read<SalesBloc>().add(const SalesRefreshed());
                },
                child: Text(
                  'Qayta urinish',
                  style: TextStyle(fontWeight: FontWeight.w700, color: c.badInk),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Klaviatura ochilganda bolasini yashiradi.
class HideWhenKeyboard extends StatelessWidget {
  const HideWhenKeyboard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => MediaQuery.viewInsetsOf(context).bottom > 0 ? const SizedBox.shrink() : child;
}

/// Internet yo'q, ma'lumot telefondagi nusxadan: qachon yuklangani va "Yangilash".
class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ValueListenableBuilder<DateTime?>(
      valueListenable: OfflineCache.offlineSince,
      builder: (context, since, _) {
        if (since == null) return const SizedBox(width: double.infinity);
        final t = '${since.hour.toString().padLeft(2, '0')}:${since.minute.toString().padLeft(2, '0')}';
        return SafeArea(
          bottom: false,
          child: Container(
            margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
            decoration: BoxDecoration(color: c.warnBg, borderRadius: BorderRadius.circular(14)),
            child: Row(
              children: [
                Icon(Icons.wifi_off_rounded, size: 20, color: c.warnInk),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Internet yo‘q · ${formatDate(since)} $t dagi ma‘lumot',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.warnInk),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    context.read<InventoryBloc>().add(const InventoryRefreshed());
                    context.read<SalesBloc>().add(const SalesRefreshed());
                  },
                  child: Text(
                    'Yangilash',
                    style: TextStyle(fontWeight: FontWeight.w700, color: c.warnInk),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
