import 'package:flutter/material.dart';

import '../../../../core/utils/format.dart';
import '../../../../core/widgets/kit.dart';
import '../bloc/report_loader.dart';

/// Hisobot holati: xato ("Qayta urinish" bilan) yoki internetsiz nusxa (qachon olingani). Oddiy holatda — hech narsa.
/// BL-01: xatoda raqamlar umuman ko'rsatilmaydi, shuning uchun bu banner ularning o'rnida turadi.
class ReportStatusBanner extends StatelessWidget {
  const ReportStatusBanner({super.key, required this.view, required this.onRetry, this.bottom = 12});

  final ReportView view;
  final VoidCallback onRetry;

  /// Banner ostidagi bo'shliq.
  final double bottom;

  @override
  Widget build(BuildContext context) {
    final saved = view.savedAt;
    final Widget banner;
    if (view.report == null && view.error != null) {
      banner = ToneBanner(
        tone: Tone.bad,
        icon: Icons.cloud_off_rounded,
        text: 'Hisobot yuklanmadi. ${view.error}',
        trailing: TextButton(onPressed: view.loading ? null : onRetry, child: const Text('Qayta urinish')),
      );
    } else if (view.report != null && saved != null) {
      final t = '${saved.hour.toString().padLeft(2, '0')}:${saved.minute.toString().padLeft(2, '0')}';
      banner = ToneBanner(
        tone: Tone.warn,
        icon: Icons.wifi_off_rounded,
        text: 'Internet yo‘q · ${formatDate(saved)} $t dagi server hisoboti',
        trailing: TextButton(onPressed: view.loading ? null : onRetry, child: const Text('Yangilash')),
      );
    } else {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: banner,
    );
  }
}
