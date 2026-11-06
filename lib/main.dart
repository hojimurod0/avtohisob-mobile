import 'dart:async';

import 'package:flutter/material.dart';

import 'app/app.dart';
import 'core/di/injection.dart';
import 'core/services/push_service.dart';
import 'core/services/sms_service.dart';
import 'core/theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initThemeMode();
  await configureDependencies();
  // Eskiz endi ishlatilmaydi: eski login/parol telefondan o'chiriladi (kutilmaydi).
  unawaited(SmsService.removeLegacyEskizData());
  // Push (Firebase). google-services.json bo'lmasa jim o'tadi, ilova odatdagidek ishlaydi.
  await sl<PushService>().init();
  runApp(const AvtoSavdoApp());
}
