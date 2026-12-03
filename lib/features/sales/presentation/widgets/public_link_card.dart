import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_info.dart';
import '../../../../core/error/app_failure.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/kit.dart';
import '../../domain/entities/sale.dart';
import '../../domain/logic/sms_templates.dart';
import '../../domain/usecases/sales_usecases.dart';
import 'share_message_sheet.dart';

/// Shartnomadagi "Qarz havolasi" (faqat nasiya): mijoz to'lov jadvali va qoldiqni login'siz ko'radi.
/// Yaratish, nusxa olish, SMS/Telegram'da yuborish va bekor qilish. Manzil — `AppInfo.webUrl/q/<token>`.
class PublicLinkCard extends StatefulWidget {
  const PublicLinkCard({super.key, required this.sale, this.dealership = '', this.site = AppInfo.webUrl});

  final Sale sale;
  final String dealership;

  /// Sayt manzili (testlar uchun almashtiriladi).
  final String site;

  @override
  State<PublicLinkCard> createState() => _PublicLinkCardState();
}

class _PublicLinkCardState extends State<PublicLinkCard> {
  late String _token = widget.sale.publicLinkToken;
  bool _busy = false;

  @override
  void didUpdateWidget(covariant PublicLinkCard old) {
    super.didUpdateWidget(old);
    // Sotuvlar qayta yuklansa (boshqa qurilmada yaratilgan/bekor qilingan) — serverdagi holat.
    if (old.sale.publicLinkToken != widget.sale.publicLinkToken && !_busy) _token = widget.sale.publicLinkToken;
  }

  String get _url => AppInfo.publicDebtUrl(_token, site: widget.site);

  Future<void> _run(Future<void> Function(PublicDebtLink links, int saleId) task) async {
    final messenger = ScaffoldMessenger.of(context);
    final links = context.read<PublicDebtLink>();
    setState(() => _busy = true);
    try {
      await task(links, widget.sale.id!);
    } on AppFailure catch (e) {
      showMessage(messenger, e.message, error: true);
    } catch (_) {
      showMessage(messenger, 'Kutilmagan xatolik. Qaytadan urinib ko‘ring', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _create() => _run((links, id) async {
    final token = await links.create(id);
    if (mounted) setState(() => _token = token);
  });

  Future<void> _revoke() async {
    final ok = await confirmAction(
      context,
      title: 'Havolani bekor qilish',
      message: 'Eski havola darhol ishlamay qoladi. Kerak bo‘lsa, keyin yangisini yaratish mumkin.',
      confirmLabel: 'Bekor qilish',
      destructive: true,
    );
    if (!ok || !mounted) return;
    await _run((links, id) async {
      await links.revoke(id);
      if (mounted) setState(() => _token = '');
    });
  }

  Future<void> _copy() async {
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: _url));
    showMessage(messenger, 'Havola nusxalandi');
  }

  void _send() => showShareMessageSheet(
    context,
    title: 'Qarz havolasini yuborish',
    phone: widget.sale.buyerPhone,
    message: SmsTemplates.publicLinkMessage(buyerName: widget.sale.buyerName, link: _url, dealership: widget.dealership),
  );

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hasLink = _token.isNotEmpty;
    final configured = widget.site.isNotEmpty;
    Widget action(IconData icon, String label, VoidCallback? onTap, {bool danger = false}) => Expanded(
      child: OutlinedButton.icon(
        onPressed: _busy ? null : onTap,
        style: OutlinedButton.styleFrom(
          foregroundColor: danger ? c.bad : c.accent,
          side: BorderSide(color: c.line),
          minimumSize: const Size(0, 42),
          padding: const EdgeInsets.symmetric(horizontal: 6),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
        ),
        icon: Icon(icon, size: 17),
        label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
    );

    return Panel(
      radius: 16,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.link_rounded, size: 20, color: c.accent),
              const SizedBox(width: 8),
              const Expanded(
                child: Text('Qarz havolasi', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              ),
              if (_busy) const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Mijoz to‘lov jadvali va qoldiq qarzini login’siz, telefonida ko‘radi. '
            'Pasport, telefon va boshqa ma’lumotlar ko‘rinmaydi.',
            style: TextStyle(fontSize: 13, color: c.muted, height: 1.4),
          ),
          const SizedBox(height: 12),
          if (!configured)
            Text(
              'Sayt manzili sozlanmagan',
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: c.warnInk),
            )
          else if (!hasLink)
            BigButton(label: 'Havola yaratish', icon: Icons.add_link_rounded, busy: _busy, onPressed: _busy ? null : _create)
          else ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(color: c.track, borderRadius: BorderRadius.circular(12)),
              child: SelectableText(_url, maxLines: 2, style: TextStyle(fontSize: 13.5, color: c.ink)),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                action(Icons.copy_rounded, 'Nusxa', _copy),
                const SizedBox(width: 8),
                action(Icons.send_rounded, 'Yuborish', _send),
                const SizedBox(width: 8),
                action(Icons.link_off_rounded, 'Bekor', _revoke, danger: true),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
