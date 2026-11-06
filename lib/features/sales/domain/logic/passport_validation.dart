/// Mijoz hujjati: ID-karta / pasport raqami ("AD1234567") va JShShIR (14 raqam).
/// Qoidalar sayt va backend bilan bir xil (BACKEND-VAZIFALAR-v1.4.md, 1.2-bo'lim).
library;

const pinflLength = 14;
const docNumberLength = 9;

/// Bo'sh — xato emas (ixtiyoriy). To'ldirilgan bo'lsa to'liq va to'g'ri bo'lishi kerak.
String? validateDocNumber(String value) {
  final v = value.trim();
  if (v.isEmpty) return null;
  if (!RegExp(r'^[A-Z]{2}').hasMatch(v)) return '2 ta lotin harfi (AD)';
  if (!RegExp(r'^[A-Z]{2}\d{7}$').hasMatch(v)) return '2 harf + 7 raqam';
  return null;
}

String? validatePinfl(String value) {
  final v = value.trim();
  if (v.isEmpty) return null;
  if (v.length != pinflLength) return '$pinflLength ta raqam (hozir ${v.length})';
  if (!RegExp(r'^[1-6]').hasMatch(v)) return '1–6 bilan boshlanadi';
  return null;
}

/// Kiritishda: dastlabki 2 belgi — faqat lotin harfi (katta), keyingi 7 tasi — faqat raqam.
/// Kirill harflari mos lotinchaga o'giriladi (АВ → AB).
String cleanDocNumber(String raw) {
  const cyr = {'А': 'A', 'В': 'B', 'С': 'C', 'Е': 'E', 'К': 'K', 'М': 'M', 'Н': 'H', 'О': 'O', 'Р': 'P', 'Т': 'T', 'Х': 'X'};
  final letters = StringBuffer();
  final digits = StringBuffer();
  for (final ch0 in raw.toUpperCase().split('')) {
    final ch = cyr[ch0] ?? ch0;
    if (letters.length < 2) {
      if (RegExp('[A-Z]').hasMatch(ch)) letters.write(ch);
    } else if (RegExp(r'\d').hasMatch(ch) && digits.length < 7) {
      digits.write(ch);
    }
  }
  return '$letters$digits';
}

/// "AD1234567" → "AD 1234567" (ko'rsatish uchun).
String formatDocNumber(String v) => v.length > 2 ? '${v.substring(0, 2)} ${v.substring(2)}' : v;
