const _uzMonths = ['yanvar', 'fevral', 'mart', 'aprel', 'may', 'iyun', 'iyul', 'avgust', 'sentabr', 'oktabr', 'noyabr', 'dekabr'];

/// Raqam xonalarga ajratilgan, belgisiz: 4550 -> "4 550" (kiritish maydonlari va SMS uchun).
String formatMoneyPlain(int value) {
  final digits = value.abs().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(' ');
    buffer.write(digits[i]);
  }
  return value < 0 ? '-$buffer' : buffer.toString();
}

/// Ekranda ko'rinadigan summa dollarda: 4550 -> "$4 550", -200 -> "-$200".
String formatMoney(int value) => value < 0 ? '-\$${formatMoneyPlain(-value)}' : '\$${formatMoneyPlain(value)}';

/// Summalar dollarda: 4550 → "$4 550".
String formatSom(int value) => formatMoney(value);

/// Narx dollarda: "$4 550"; 1 milliondan oshsa — "1,2 mln". [withSuffix] eski chaqiruvlar uchun qoldi.
String formatMln(int value, {bool withSuffix = true}) {
  final abs = value.abs();
  if (abs >= 1000000) {
    final double mln = value / 1e6;
    final rounded = mln.roundToDouble();
    if ((mln - rounded).abs() < 0.001) {
      return '${rounded.toInt()} mln';
    } else {
      String str = mln.toStringAsFixed(2);
      if (str.endsWith('0')) {
        str = str.substring(0, str.length - 1);
      }
      return '${str.replaceAll('.', ',')} mln';
    }
  }
  return formatMoney(value);
}

/// Valyuta yozuvi: summalar dollarda, belgisiz ko'rsatiladi.
String currencyLabel(String currency) => '';

String formatShortMoney(int value) {
  final abs = value.abs();
  if (abs >= 1000000000) return '${_decimal(value / 1e9, 2)} mlrd';
  if (abs >= 1000000) return '${_decimal(value / 1e6, 1)} mln';
  return formatMoney(value);
}

String _decimal(double value, int digits) => value.toStringAsFixed(digits).replaceAll('.', ',');

int parseMoney(String text) {
  final digits = text.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty) return 0;
  return int.tryParse(digits) ?? 0;
}

String formatPercent(double value) {
  final fixed = value == value.roundToDouble() ? value.toStringAsFixed(0) : value.toStringAsFixed(1);
  return '${fixed.replaceAll('.', ',')}%';
}

String formatDate(DateTime value) => '${value.day} ${_uzMonths[value.month - 1]} ${value.year}';

String normalizePlate(String value) => value.replaceAll(RegExp(r'\s'), '').toUpperCase();

/// "5-noyabr"
String formatDayMonth(DateTime value) => '${value.day}-${_uzMonths[value.month - 1]}';

/// "Oktabr"
String monthName(DateTime value) {
  final name = _uzMonths[value.month - 1];
  return name[0].toUpperCase() + name.substring(1);
}

/// Telefon raqamidagi faqat 9 ta raqamni ajratib oladi (+998 siz).
String cleanPhoneDigits(String text) {
  var digits = text.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.startsWith('998')) {
    digits = digits.substring(3);
  }
  if (digits.length > 9) {
    digits = digits.substring(0, 9);
  }
  return digits;
}

/// 9 ta raqamni "+998 94 009 03 56" ko'rinishida formatlaydi.
String formatPhoneNumber(String raw) {
  final digits = cleanPhoneDigits(raw);
  if (digits.isEmpty) return '';
  final buffer = StringBuffer('+998');
  for (var i = 0; i < digits.length; i++) {
    if (i == 0 || i == 2 || i == 5 || i == 7) {
      buffer.write(' ');
    }
    buffer.write(digits[i]);
  }
  return buffer.toString();
}

/// O'zbekiston telefon raqamlari uchun avtomatik maska: "+998 94 009 03 56".
/// Prefiksdan keyin aynan 9 ta raqam qabul qiladi.
/// 9 ta raqamni "+998" siz ko'rsatadi: "94 009 03 56" (kirish maydoni uchun, "+998" alohida turadi).
String formatLocalPhone(String nineDigits) {
  final buffer = StringBuffer();
  for (var i = 0; i < nineDigits.length; i++) {
    if (i == 2 || i == 5 || i == 7) buffer.write(' ');
    buffer.write(nineDigits[i]);
  }
  return buffer.toString();
}
