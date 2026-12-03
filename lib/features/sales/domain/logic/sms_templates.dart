import '../../../../core/utils/format.dart';
import '../entities/sale.dart';
import 'installment.dart';

/// Professional o'zbekcha SMS matnlari generatori (sof Dart biznes-mantig'i).
class SmsTemplates {
  const SmsTemplates._();

  static String _d(DateTime x) => '${x.day.toString().padLeft(2, '0')}.${x.month.toString().padLeft(2, '0')}.${x.year}';

  /// Summalar ilovadagidek valyuta belgisisiz yoziladi (`currencyLabel`).
  /// SMS'da ham ilovadagidek dollar belgisi bilan: "\$6 000".
  static String _money(int v) => formatMoney(v);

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

  /// Qarzdorga qo'lda yuboriladigan eslatma (SMS, Telegram yoki nusxa — vebdagi `reminderSms` bilan bir xil):
  /// salon nomi, mashina, kechikish (kun va summa), keyingi to'lov, umumiy qoldiq va mijoz havolasi (bo'lsa).
  static String debtReminder({
    required Sale sale,
    required SaleSummary summary,
    required String carModel,
    String dealership = '',
    String? link,
    DateTime? today,
  }) {
    final day = DateTime((today ?? DateTime.now()).year, (today ?? DateTime.now()).month, (today ?? DateTime.now()).day);
    // Kechikkan bo'lsa "keyingi" — muddati hali kelmagan birinchi to'lanmagan oy.
    final next = summary.isOverdue
        ? summary.schedule.where((i) => i.left > 0 && !i.dueDate.isBefore(day)).firstOrNull
        : summary.next;
    final salon = dealership.trim();
    return [
      'Hurmatli ${_firstName(sale.buyerName)}!',
      '${salon.isEmpty ? '' : '$salon: '}“$carModel” bo‘yicha to‘lov eslatmasi.',
      if (summary.isOverdue)
        'To‘lov ${summary.overdueDays} kun kechikdi: ${_money(summary.overdueAmount)}. Iltimos, zudlik bilan to‘lang.',
      if (next != null) 'Keyingi to‘lov: ${_d(next.dueDate)} — ${_money(next.left)}.',
      'Umumiy qoldiq: ${_money(summary.remaining)}.',
      if (link != null && link.isNotEmpty) 'To‘lov jadvali: $link',
      'Savollar bo‘lsa, biz bilan bog‘laning.',
    ].join('\n');
  }

  /// Mijozga ochiq qarz havolasini yuborish matni.
  static String publicLinkMessage({required String buyerName, required String link, String dealership = ''}) {
    final salon = dealership.trim();
    return 'Hurmatli ${_firstName(buyerName)}! ${salon.isEmpty ? '' : '$salon: '}'
        'to‘lov jadvalingiz va qoldiq qarzingizni shu havolada ko‘rishingiz mumkin:\n$link';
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

