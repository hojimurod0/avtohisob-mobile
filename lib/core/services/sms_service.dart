import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/format.dart';
import '../utils/launchers.dart';
import '../../features/sales/domain/entities/sale.dart';
import '../../features/sales/domain/logic/installment.dart';

/// Professional o'zbekcha SMS matnlari generatori.
class SmsTemplates {
  const SmsTemplates._();

  static String _d(DateTime x) => '${x.day.toString().padLeft(2, '0')}.${x.month.toString().padLeft(2, '0')}.${x.year}';

  /// Summalar ilovadagidek valyuta belgisisiz yoziladi (`currencyLabel`).
  static String _money(int v) => formatMoneyPlain(v);

  static String _firstName(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    return parts.isEmpty || parts.first.isEmpty ? 'mijoz' : parts.first;
  }

  /// Navbatdagi to'lov eslatmasi: qaysi oy, qancha, qachongacha va umumiy qolgan qarz.
  static String paymentReminder({
    required String buyerName,
    required String carModel,
    required int amount,
    required DateTime dueDate,
    int? monthNumber,
    int? months,
    int? remaining,
    String signature = 'AvtoHisob',
  }) {
    final which = monthNumber == null
        ? 'Navbatdagi to‘lov'
        : (months == null ? '$monthNumber-oy to‘lovi' : '$monthNumber-oy to‘lovi ($months oydan)');
    return [
      'Hurmatli ${_firstName(buyerName)}!',
      '$carModel bo‘yicha eslatma:',
      '$which: ${_money(amount)}',
      'To‘lov kuni: ${_d(dueDate)}',
      if (remaining != null) 'Umumiy qolgan qarz: ${_money(remaining)}',
      'O‘z vaqtida to‘lashingizni so‘raymiz.',
      signature,
    ].join('\n');
  }

  /// Kechikkan qarz: necha kun, qancha kechikkan, umumiy qarz va navbatdagi to'lov.
  static String overdueWarning({
    required String buyerName,
    required String carModel,
    required int amount,
    required int overdueDays,
    int? overdueMonths,
    int? remaining,
    String signature = 'AvtoHisob',
  }) {
    return [
      'Hurmatli ${_firstName(buyerName)}!',
      '$carModel bo‘yicha to‘lovingiz $overdueDays kun kechikmoqda.',
      'Kechikkan summa: ${_money(amount)}${overdueMonths != null && overdueMonths > 1 ? ' ($overdueMonths oylik)' : ''}',
      if (remaining != null) 'Umumiy qolgan qarz: ${_money(remaining)}',
      'Iltimos, imkon qadar tezroq to‘lang yoki biz bilan bog‘laning.',
      signature,
    ].join('\n');
  }

  /// Sotuvdan keyin xaridorga: mashina qanchaga sotildi, qancha to'landi, qancha qoldi,
  /// necha oy va har oy qancha, birinchi va oxirgi to'lov qachon.
  static String saleConfirmation({
    required String buyerName,
    required String carModel,
    String carPlate = '',
    required bool isPlan,
    required int price,
    required int paid,
    required int remaining,
    DateTime? saleDate,
    int months = 0,
    int monthly = 0,
    int lastMonthly = 0,
    DateTime? firstDue,
    DateTime? lastDue,
    String signature = 'AvtoHisob',
  }) {
    final car = carPlate.isEmpty ? carModel : '$carModel ($carPlate)';
    if (!isPlan) {
      return [
        'Hurmatli ${_firstName(buyerName)}! $car xaridingiz bilan tabriklaymiz.',
        if (saleDate != null) 'Sotuv sanasi: ${_d(saleDate)}',
        'Mashina narxi: ${_money(price)}',
        'To‘liq to‘landi, qarzingiz yo‘q.',
        'Rahmat! $signature',
      ].join('\n');
    }
    return [
      'Hurmatli ${_firstName(buyerName)}! $car xaridingiz bilan tabriklaymiz.',
      if (saleDate != null) 'Sotuv sanasi: ${_d(saleDate)}',
      'Mashina narxi: ${_money(price)}',
      'Siz to‘ladingiz: ${_money(paid)}',
      'Qolgan qarz: ${_money(remaining)}',
      'Muddat: $months oy, har oy ${_money(monthly)}',
      if (months > 1 && lastMonthly > 0 && lastMonthly != monthly) 'Oxirgi oy: ${_money(lastMonthly)}',
      if (firstDue != null) '1-to‘lov kuni: ${_d(firstDue)}',
      if (lastDue != null && months > 1) 'Oxirgi to‘lov: ${_d(lastDue)}',
      'Har oy shu kunda to‘lashingizni so‘raymiz.',
      signature,
    ].join('\n');
  }

  /// Mijoz kartasidagi "SMS" tugmasi: kechikkan bo'lsa — ogohlantirish, aks holda navbatdagi to'lov eslatmasi.
  static String reminderFor({required Sale sale, required SaleSummary summary, required String carModel, String signature = 'AvtoHisob'}) {
    if (summary.isOverdue) {
      return overdueWarning(
        buyerName: sale.buyerName,
        carModel: carModel,
        amount: summary.overdueAmount,
        overdueDays: summary.overdueDays,
        overdueMonths: summary.schedule.where((e) => e.state == InstallmentState.overdue).length,
        remaining: summary.remaining,
        signature: signature,
      );
    }
    final next = summary.next;
    if (next != null) {
      return paymentReminder(
        buyerName: sale.buyerName,
        carModel: carModel,
        amount: next.left,
        dueDate: next.dueDate,
        monthNumber: next.number,
        months: sale.months,
        remaining: summary.remaining,
        signature: signature,
      );
    }
    return 'Assalomu alaykum, ${sale.buyerName}! $signature';
  }

  /// To'lov qabul qilinganlik tasdig'i (SMS Kvitansiya/Chek).
  static String paymentReceipt({
    required String receiptNumber,
    required String buyerName,
    required String carModel,
    required int amount,
    required int remainingAfter,
  }) {
    return 'Hurmatli $buyerName! “$carModel” uchun ${_money(amount)} to‘lov qabul qilindi. Kvitansiya №$receiptNumber. Qoldiq qarz: ${_money(remainingAfter)}. Rahmat!';
  }

  /// To'liq shartnoma matni (Telegram, WhatsApp yoki tizim orqali ulashish uchun).
  static String fullContractText({
    required Sale sale,
    required SaleSummary summary,
    required String carModel,
    required String carPlate,
    int? carYear,
  }) {
    const cur = '';
    final buf = StringBuffer()
      ..writeln('📄 AVTOMOBIL BO‘LIB TO‘LASH SHARTNOMASI')
      ..writeln('Sana: ${formatDate(sale.saleDate)}')
      ..writeln('----------------------------------------')
      ..writeln('👤 XARIDOR:')
      ..writeln('Ism, familiya: ${sale.buyerName}')
      ..writeln('Telefon: ${sale.buyerPhone.isEmpty ? "—" : sale.buyerPhone}')
      ..writeln('')
      ..writeln('🚗 AVTOMOBIL:')
      ..writeln('Model: $carModel')
      ..writeln('Yili: ${carYear != null ? "$carYear-yil" : "—"}')
      ..writeln('Davlat raqami: ${carPlate.isEmpty ? "—" : carPlate}')
      ..writeln('')
      ..writeln('💰 TO‘LOV SHARTLARI:')
      ..writeln('Umumiy narx: ${formatMoneyPlain(sale.price)} $cur')
      ..writeln('Boshlang‘ich to‘lov: ${formatMoneyPlain(sale.downPayment)} $cur')
      ..writeln('Qoldiq summa: ${formatMoneyPlain(summary.remaining)} $cur')
      ..writeln('Muddat: ${sale.months} oy')
      ..writeln(
        sale.hasCustomSchedule ? 'Oylik to‘lov: grafik bo‘yicha (pastda)' : 'Oylik to‘lov: ${formatMoneyPlain(sale.monthlyPayment)} $cur',
      )
      ..writeln('----------------------------------------')
      ..writeln('📅 OYLIK TO‘LOV GRAFIGI:');

    for (final item in summary.schedule) {
      final status = item.state == InstallmentState.paid ? '✓ To‘langan' : '${formatMoneyPlain(item.left)} $cur';
      buf.writeln('${item.number}-oy (${formatDate(item.dueDate)}): $status');
    }

    buf
      ..writeln('----------------------------------------')
      ..writeln('AvtoHisob hisob tizimi orqali shakllantirildi.');

    return buf.toString();
  }
}

/// SMS yuborish: telefonning SMS ilovasi tayyor matn va raqam bilan ochiladi —
/// xodim matnni ko'rib, o'zi "Yuborish" ni bosadi. Avtomatik (Eskiz va h.k.) yuborish yo'q.
class SmsService {
  /// Eski versiyalar Eskiz login va parolini telefonda saqlagan. Eskiz endi ishlatilmaydi —
  /// ilova ochilganda bu qoldiqlar bir marta o'chiriladi (xato bo'lsa jim o'tadi).
  static Future<void> removeLegacyEskizData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final key in const ['sms_provider', 'sms_eskiz_email', 'sms_eskiz_password', 'sms_auto_send']) {
        await prefs.remove(key);
      }
      await const FlutterSecureStorage().delete(key: 'sms_eskiz_password');
    } catch (_) {}
  }

  Future<bool> send({required BuildContext context, required String phone, required String message}) async {
    if (context.mounted) await sendSms(context, phone, body: message);
    return true;
  }
}
