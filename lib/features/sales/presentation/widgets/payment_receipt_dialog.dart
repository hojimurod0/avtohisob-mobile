import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_info.dart';
import '../../../../core/services/sms_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/utils/launchers.dart';
import '../../domain/entities/payment.dart';
import '../../domain/logic/sms_templates.dart';
import '../../../../core/widgets/motion.dart';

/// Rasmiy fiskal integratsiya bo'lmagani uchun "To‘lov tasdig‘i" (Kvitansiya) deb nomlanadi.
class PaymentReceiptDialog extends StatelessWidget {
  const PaymentReceiptDialog({
    super.key,
    required this.receiptNumber,
    required this.buyerName,
    required this.buyerPhone,
    required this.carModel,
    required this.carPlate,
    required this.amount,
    required this.currency,
    required this.date,
    required this.method,
    required this.remainingAfter,
    this.note = '',
    this.saleId,
    this.smsService,
  });

  final String receiptNumber;
  final String buyerName;
  final String buyerPhone;
  final String carModel;
  final String carPlate;
  final int amount;
  final String currency;
  final DateTime date;
  final PaymentMethod method;
  final int remainingAfter;
  final String note;

  /// Saytdagi shartnoma sahifasi uchun (`/clients/<id>`); yo'q bo'lsa — havola chiqmaydi.
  final int? saleId;
  final SmsService? smsService;

  SmsService _resolveSms(BuildContext context) {
    if (smsService != null) return smsService!;
    try {
      return context.read<SmsService>();
    } catch (_) {
      return SmsService();
    }
  }

  static Future<void> show(
    BuildContext context, {
    required String receiptNumber,
    required String buyerName,
    required String buyerPhone,
    required String carModel,
    required String carPlate,
    required int amount,
    required String currency,
    required DateTime date,
    required PaymentMethod method,
    required int remainingAfter,
    String note = '',
    int? saleId,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PaymentReceiptDialog(
        receiptNumber: receiptNumber,
        buyerName: buyerName,
        buyerPhone: buyerPhone,
        carModel: carModel,
        carPlate: carPlate,
        amount: amount,
        currency: currency,
        date: date,
        method: method,
        remainingAfter: remainingAfter,
        note: note,
        saleId: saleId,
      ),
    );
  }

  String _buildShareText() {
    final buffer = StringBuffer()
      ..writeln('🧾 TO‘LOV TASDIG‘I')
      ..writeln('№ $receiptNumber')
      ..writeln('Sana: ${formatDate(date)}')
      ..writeln('--------------------------------')
      ..writeln('Mijoz: $buyerName ${buyerPhone.isNotEmpty ? "(${formatPhoneNumber(buyerPhone)})" : ""}')
      ..writeln('Avtomobil: $carModel ${carPlate.isNotEmpty ? "($carPlate)" : ""}')
      ..writeln('To‘lov usuli: ${method.label}')
      ..writeln('Qabul qilingan summa: ${formatMoney(amount)} ${currencyLabel(currency)}')
      ..writeln('To‘lovdan keyingi qarz: ${formatMoney(remainingAfter)} ${currencyLabel(currency)}');
    if (note.isNotEmpty) {
      buffer.writeln('Izoh: $note');
    }
    buffer
      ..writeln('--------------------------------')
      ..writeln('“AvtoHisob” hisob tizimi orqali qayd etildi.');
    return buffer.toString();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final formattedAmount = '${formatMoney(amount)} ${currencyLabel(currency)}';
    final formattedRemaining = '${formatMoney(remainingAfter)} ${currencyLabel(currency)}';

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 420),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: c.line),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 24, offset: const Offset(0, 8))],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: c.okBg,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                children: [
                  SuccessBadge(size: 52, color: c.accent, iconColor: c.onAccent),
                  const SizedBox(height: 12),
                  Text(
                    'To‘lov muvaffaqiyatli qabul qilindi',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.okInk),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '№ $receiptNumber · ${formatDate(date)}',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.okInk.withValues(alpha: 0.85)),
                  ),
                ],
              ),
            ),

            // Details
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
              child: Column(
                children: [
                  _receiptRow(c, 'Mijoz', buyerName),
                  if (buyerPhone.isNotEmpty) _receiptRow(c, 'Telefon', formatPhoneNumber(buyerPhone)),
                  _receiptRow(c, 'Avtomobil', carPlate.isNotEmpty ? '$carModel · $carPlate' : carModel),
                  _receiptRow(c, 'To‘lov usuli', method.label),
                  if (note.isNotEmpty) _receiptRow(c, 'Izoh', note),
                  const Divider(height: 24),
                  _receiptRow(c, 'Qabul qilingan summa', formattedAmount, highlight: true, highlightColor: c.accent),
                  const SizedBox(height: 6),
                  _receiptRow(
                    c,
                    'To‘lovdan keyingi qoldiq',
                    remainingAfter == 0 ? 'To‘liq yopildi' : formattedRemaining,
                    highlight: true,
                    highlightColor: remainingAfter == 0 ? c.okInk : c.ink,
                  ),
                ],
              ),
            ),

            // Actions
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Column(
                children: [
                  if (buyerPhone.isNotEmpty) ...[
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () {
                          final sms = SmsTemplates.paymentReceipt(
                            receiptNumber: receiptNumber,
                            buyerName: buyerName,
                            carModel: carModel,
                            amount: amount,
                            remainingAfter: remainingAfter,
                          );
                          _resolveSms(context).send(context: context, phone: buyerPhone, message: sms);
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: c.accent,
                          foregroundColor: c.onAccent,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                        icon: const Icon(Icons.sms_rounded, size: 20),
                        label: const Text('Mijozga SMS chek yuborish', style: TextStyle(fontWeight: FontWeight.w700)),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => shareText(context, _buildShareText(), subject: 'To‘lov tasdig‘i: $receiptNumber'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: c.ink,
                            side: BorderSide(color: c.field),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                          ),
                          icon: const Icon(Icons.share_outlined, size: 18),
                          label: const Text('Ulashish', style: TextStyle(fontWeight: FontWeight.w600)),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: buyerPhone.isNotEmpty
                            ? OutlinedButton(
                                onPressed: () => Navigator.pop(context),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: c.muted,
                                  side: BorderSide(color: c.field),
                                  padding: const EdgeInsets.symmetric(vertical: 14),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                ),
                                child: const Text('Yopish', style: TextStyle(fontWeight: FontWeight.w600)),
                              )
                            : FilledButton(
                                onPressed: () => Navigator.pop(context),
                                style: FilledButton.styleFrom(
                                  backgroundColor: c.accent,
                                  foregroundColor: c.onAccent,
                                  padding: const EdgeInsets.symmetric(vertical: 14),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                ),
                                child: const Text('Tayyor', style: TextStyle(fontWeight: FontWeight.w700)),
                              ),
                      ),
                    ],
                  ),
                  if (saleId case final id?) ...[
                    const SizedBox(height: 6),
                    TextButton.icon(
                      onPressed: () => openWebsite(context, AppInfo.saleUrl(id)),
                      style: TextButton.styleFrom(foregroundColor: c.accent),
                      icon: const Icon(Icons.open_in_new_rounded, size: 18),
                      label: const Text('Hisobotni saytda ko‘rish', style: TextStyle(fontWeight: FontWeight.w600)),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _receiptRow(AppColors c, String label, String value, {bool highlight = false, Color? highlightColor}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 13, color: c.muted)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontSize: highlight ? 15 : 13,
                fontWeight: highlight ? FontWeight.w700 : FontWeight.w600,
                color: highlightColor ?? c.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
