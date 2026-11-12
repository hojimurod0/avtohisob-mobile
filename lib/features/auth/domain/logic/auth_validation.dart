import '../../../../core/utils/format.dart';

/// O'zbekiston mobil operator kodlari (+998 dan keyingi 2 raqam).
const _uzOperatorCodes = {'20', '33', '50', '55', '71', '77', '88', '90', '91', '93', '94', '95', '97', '98', '99'};

/// Telefon raqamini tekshiradi. To'g'ri bo'lsa null, aks holda xato matni.
String? validateUzPhone(String? value) {
  final digits = cleanPhoneDigits(value ?? '');
  if (digits.isEmpty) return 'Telefon raqamini kiriting';
  if (digits.length < 9) return 'Raqam to‘liq emas: yana ${9 - digits.length} ta raqam kiriting';
  if (!_uzOperatorCodes.contains(digits.substring(0, 2))) return 'Operator kodi noto‘g‘ri (${digits.substring(0, 2)})';
  return null;
}

/// Parol (PIN) tekshiruvi: backend talabi — aynan 4 xonali raqam.
String? validatePassword(String? value) {
  final v = value ?? '';
  if (v.isEmpty) return 'Parolni kiriting';
  if (!RegExp(r'^\d{4}$').hasMatch(v)) return 'Parol 4 xonali raqam (PIN) bo‘lishi kerak';
  return null;
}

