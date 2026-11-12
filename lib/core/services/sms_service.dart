import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/launchers.dart';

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
