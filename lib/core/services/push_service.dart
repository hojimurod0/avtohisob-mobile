import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Ilova yopiq/fonda bo'lganda kelgan xabar.
@pragma('vm:entry-point')
Future<void> firebaseBackgroundHandler(RemoteMessage message) async {
  try {
    // `notification` qismi bor xabarni Android fonda o'zi ko'rsatadi — yana ko'rsatilsa, ikki marta chiqadi.
    if (message.notification != null) return;
    await Firebase.initializeApp();
    final title = message.data['title']?.toString();
    final body = message.data['body']?.toString();
    if (title == null && body == null) return;

    final local = FlutterLocalNotificationsPlugin();
    final shown = PaymentPushGroup.prepare(message, title ?? 'AvtoSavdo', body ?? '');
    await local.show(
      id: shown.id,
      title: shown.title,
      body: shown.body,
      notificationDetails: NotificationDetails(android: PushService.androidDetails(shown.lines)),
    );
  } catch (e) {
    debugPrint('Background push xatosi: $e');
  }
}

/// Bir mijozning bir kundagi to'lov xabarlari telefonda bitta bildirishnomaga yig'iladi:
/// har yangi to'lov oldingisining o'rnini egallaydi va ichida hamma to'lovlar qatori ko'rinadi.
class PaymentPushGroup {
  PaymentPushGroup._(this.id, this.title, this.body, this.lines);

  final int id;
  final String title;
  final String body;

  /// Bir nechta to'lov bo'lsa — har biri alohida qator (Android "inbox" ko'rinishi).
  final List<String> lines;

  static final _lines = <String, List<String>>{};

  static PaymentPushGroup prepare(RemoteMessage message, String title, String body) {
    final type = (message.data['type'] ?? '').toString().toLowerCase();
    final saleId = (message.data['sale_id'] ?? '').toString();
    if (!type.contains('payment') || type.contains('void') || saleId.isEmpty) {
      return PaymentPushGroup._(message.hashCode & 0x7fffffff, title, body, const []);
    }
    final now = DateTime.now();
    final key = 'payment|$saleId|${now.year}-${now.month}-${now.day}';
    final lines = _lines.putIfAbsent(key, () => [])..add(body.isEmpty ? title : body);
    final id = key.hashCode & 0x7fffffff;
    if (lines.length == 1) return PaymentPushGroup._(id, title, body, const []);
    return PaymentPushGroup._(id, '${lines.length} ta to‘lov', lines.last, List.of(lines));
  }
}

/// Firebase Cloud Messaging (push bildirishnomalar).
///
/// `android/app/google-services.json` bo'lmasa Firebase ishga tushmaydi: [isAvailable] false,
/// ilova esa odatdagidek ishlayveradi (faqat push kelmaydi).
class PushService {
  static const channelId = 'server_push';

  final _local = FlutterLocalNotificationsPlugin();
  final _messages = StreamController<RemoteMessage>.broadcast();
  final _opened = StreamController<RemoteMessage>.broadcast();
  Future<bool>? _ready;

  /// Ilova ochiq paytida kelgan xabarlar (ro'yxatni yangilash uchun).
  Stream<RemoteMessage> get onMessage => _messages.stream;

  /// Foydalanuvchi bildirishnomani bosib ilovani ochganda.
  Stream<RemoteMessage> get onOpened => _opened.stream;

  bool _available = false;
  bool get isAvailable => _available;

  Future<bool> init() => _ready ??= _init();

  Future<bool> _init() async {
    try {
      await Firebase.initializeApp();
    } catch (e) {
      debugPrint('Firebase sozlanmagan (google-services.json yo‘q?): $e');
      return false;
    }
    try {
      FirebaseMessaging.onBackgroundMessage(firebaseBackgroundHandler);
      await _initLocal();

      final messaging = FirebaseMessaging.instance;
      await messaging.setForegroundNotificationPresentationOptions(alert: true, badge: true, sound: true);

      FirebaseMessaging.onMessage.listen((message) {
        _messages.add(message);
        _showForeground(message);
      });
      FirebaseMessaging.onMessageOpenedApp.listen(_opened.add);
      final initial = await messaging.getInitialMessage();
      if (initial != null) scheduleMicrotask(() => _opened.add(initial));

      _available = true;
      return true;
    } catch (e) {
      debugPrint('Push sozlashda xato: $e');
      return false;
    }
  }

  Future<void> _initLocal() async {
    await _local.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_car'),
        iOS: DarwinInitializationSettings(requestAlertPermission: false, requestSoundPermission: false, requestBadgePermission: false),
      ),
    );
    final android = _local.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    await android?.createNotificationChannel(
      const AndroidNotificationChannel(
        channelId,
        'Server xabarlari',
        description: 'Kechikkan to‘lovlar, bugungi to‘lovlar va boshqa xabarlar',
        importance: Importance.high,
      ),
    );
    // Server kunlik eslatmani shu kanalga yuboradi (`channelId: 'reminders'`).
    await android?.createNotificationChannel(
      const AndroidNotificationChannel(
        'reminders',
        'Kunlik eslatmalar',
        description: 'To‘lov kuni kelgan va kechikkan mijozlar',
        importance: Importance.high,
      ),
    );
  }

  static AndroidNotificationDetails androidDetails(List<String> lines) => AndroidNotificationDetails(
    channelId,
    'Server xabarlari',
    importance: Importance.high,
    priority: Priority.high,
    icon: 'ic_stat_car',
    styleInformation: lines.isEmpty
        ? const BigTextStyleInformation('')
        : InboxStyleInformation(lines, summaryText: '${lines.length} ta to‘lov'),
  );

  /// Ilova ochiq bo'lganda Android xabarni o'zi ko'rsatmaydi — mahalliy bildirishnoma bilan ko'rsatamiz.
  Future<void> _showForeground(RemoteMessage message) async {
    final n = message.notification;
    if (n == null || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final shown = PaymentPushGroup.prepare(message, n.title ?? 'AvtoSavdo', n.body ?? '');
      await _local.show(
        id: shown.id,
        title: shown.title,
        body: shown.body,
        notificationDetails: NotificationDetails(android: androidDetails(shown.lines)),
      );
    } catch (e) {
      debugPrint('Push ko‘rsatishda xato: $e');
    }
  }

  /// Oxirgi olingan FCM token (to'lovga `X-Device-Token` sifatida qo'shiladi: to'lovni kiritgan telefonga push bormasin).
  String? currentToken;

  /// Ruxsat so'raydi (Android 13+, iOS) va FCM tokenini qaytaradi. Firebase yo'q bo'lsa null.
  Future<String?> token() async {
    if (!await init()) return null;
    try {
      await FirebaseMessaging.instance.requestPermission();
      // getToken/onTokenRefresh — FCM ning barqaror API si (backend shu tokenni kutadi).
      // ignore: deprecated_member_use
      final token = await FirebaseMessaging.instance.getToken();
      // Firebase konsolidan test xabar yuborish uchun (faqat debug rejimda).
      if (kDebugMode && token != null) debugPrint('FCM token: $token');
      currentToken = token ?? currentToken;
      return token;
    } catch (e) {
      debugPrint('FCM token olinmadi: $e');
      return null;
    }
  }

  /// Token yangilanganda (Firebase vaqti-vaqti bilan almashtiradi).
  // ignore: deprecated_member_use
  Stream<String> get onTokenRefresh => _available ? FirebaseMessaging.instance.onTokenRefresh : const Stream.empty();

  Future<void> deleteToken() async {
    if (!_available) return;
    try {
      // ignore: deprecated_member_use
      await FirebaseMessaging.instance.deleteToken();
    } catch (_) {}
  }
}
