import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/services/sms_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/kit.dart';

/// Tayyor matnni qo'lda yuborish: SMS, Telegram yoki nusxa olish (avtomatik yuborish yo'q).
/// Eslatma va mijozga qarz havolasi uchun ishlatiladi. Matn yuborishdan oldin ko'rinadi.
Future<void> showShareMessageSheet(BuildContext context, {required String title, required String phone, required String message}) {
  final sms = _maybeSms(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (sheetContext) => _ShareSheet(title: title, phone: phone, message: message, sms: sms, host: context),
  );
}

SmsService? _maybeSms(BuildContext context) {
  try {
    return context.read<SmsService>();
  } catch (_) {
    return null;
  }
}

/// Telegram'da ulashish (vebdagi `telegramShareHref` bilan bir xil).
Uri telegramShareUri(String text) => Uri.parse('https://t.me/share/url?url=${Uri.encodeComponent(' ')}&text=${Uri.encodeComponent(text)}');

class _ShareSheet extends StatelessWidget {
  const _ShareSheet({required this.title, required this.phone, required this.message, required this.sms, required this.host});

  final String title;
  final String phone;
  final String message;
  final SmsService? sms;

  /// Oyna yopilgach ham xabar ko'rsatish uchun ochgan sahifa konteksti.
  final BuildContext host;

  Future<void> _sms(BuildContext context) async {
    Navigator.pop(context);
    if (sms != null && host.mounted) await sms!.send(context: host, phone: phone, message: message);
  }

  Future<void> _telegram(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(host);
    Navigator.pop(context);
    final ok = await launchUrl(telegramShareUri(message), mode: LaunchMode.externalApplication);
    if (!ok) showMessage(messenger, 'Telegram’ni ochib bo‘lmadi', error: true);
  }

  Future<void> _copy(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(host);
    Navigator.pop(context);
    await Clipboard.setData(ClipboardData(text: message));
    showMessage(messenger, 'Matn nusxalandi');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget option(IconData icon, String label, VoidCallback? onTap) => Expanded(
      child: OutlinedButton.icon(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          foregroundColor: c.accent,
          side: BorderSide(color: c.line),
          minimumSize: const Size(0, 46),
          padding: const EdgeInsets.symmetric(horizontal: 6),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
        icon: Icon(icon, size: 18),
        label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(color: c.field, borderRadius: BorderRadius.circular(2)),
            ),
          ),
          const SizedBox(height: 14),
          Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: c.track, borderRadius: BorderRadius.circular(14)),
            child: SelectableText(message, style: TextStyle(fontSize: 14, height: 1.45, color: c.ink)),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              option(Icons.sms_outlined, 'SMS', phone.trim().isEmpty || sms == null ? null : () => _sms(context)),
              const SizedBox(width: 8),
              option(Icons.send_rounded, 'Telegram', () => _telegram(context)),
              const SizedBox(width: 8),
              option(Icons.copy_rounded, 'Nusxa', () => _copy(context)),
            ],
          ),
        ],
      ),
    );
  }
}
