import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../widgets/kit.dart' show showMessage;

Future<void> callPhone(BuildContext context, String phone) async {
  final clean = phone.replaceAll(RegExp(r'[^0-9+]'), '');
  if (clean.isEmpty) {
    showMessage(ScaffoldMessenger.of(context), 'Telefon raqam kiritilmagan', error: true);
    return;
  }
  final uri = Uri.parse('tel:$clean');
  if (await canLaunchUrl(uri)) {
    await launchUrl(uri);
  } else {
    if (context.mounted) {
      showMessage(ScaffoldMessenger.of(context), 'Qo‘ng‘iroq qilib bo‘lmadi: $phone', error: true);
    }
  }
}

Future<void> sendSms(BuildContext context, String phone, {String? body}) async {
  final clean = phone.replaceAll(RegExp(r'[^0-9+]'), '');
  if (clean.isEmpty) {
    showMessage(ScaffoldMessenger.of(context), 'Telefon raqam kiritilmagan', error: true);
    return;
  }
  final params = body != null && body.isNotEmpty ? '?body=${Uri.encodeComponent(body)}' : '';
  final uri = Uri.parse('sms:$clean$params');
  if (await canLaunchUrl(uri)) {
    await launchUrl(uri);
  } else {
    if (context.mounted) {
      showMessage(ScaffoldMessenger.of(context), 'SMS yuborib bo‘lmadi: $phone', error: true);
    }
  }
}

Future<void> shareText(BuildContext context, String text, {String? subject}) async {
  try {
    await SharePlus.instance.share(ShareParams(text: text, subject: subject));
  } catch (_) {
    if (context.mounted) {
      showMessage(ScaffoldMessenger.of(context), 'Ulashib bo‘lmadi', error: true);
    }
  }
}

/// Veb-saytni brauzerda ochadi (hisobot va mijozlar saytda).
Future<void> openWebsite(BuildContext context, String url) async {
  if (url.isEmpty) {
    showMessage(ScaffoldMessenger.of(context), 'Sayt manzili sozlanmagan', error: true);
    return;
  }
  final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) {
    showMessage(ScaffoldMessenger.of(context), 'Saytni ochib bo‘lmadi: $url', error: true);
  }
}
