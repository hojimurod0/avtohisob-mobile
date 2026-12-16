import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../features/costs/domain/logic/costs.dart' show purchaseExpenseTitle;
import 'demo_car_photos.dart';

part 'demo_records.dart';
part 'demo_reports.dart';
part 'demo_routes.dart';
part 'demo_staff.dart';

/// Demo rejim: server manzili berilmaganda ilova ichidagi kichik "server".
///
/// Haqiqiy backend API shakliga mos javob beradi (shuning uchun barcha ekran va repozitoriylar
/// o'zgarishsiz ishlaydi). Ma'lumot faqat xotirada: ilova qayta ochilsa, namunaviy holatga qaytadi.
class DemoAdapter implements HttpClientAdapter {
  DemoAdapter() {
    _seed();
    _seedStaff();
  }

  static const baseUrl = 'http://demo.local/api/v1';

  /// Demo uchun Dio (haqiqiy tarmoqqa chiqmaydi).
  static Dio dio(Duration timeout) => Dio(
    BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: timeout,
      receiveTimeout: timeout,
      headers: const {'Content-Type': 'application/json', 'Accept': 'application/json'},
    ),
  )..httpClientAdapter = DemoAdapter();

  final _rnd = Random();
  var _receipt = 0;

  final _cars = <Map<String, dynamic>>[];
  final _expenses = <Map<String, dynamic>>[];
  final _overheads = <Map<String, dynamic>>[];
  final _sales = <Map<String, dynamic>>[];
  final _payments = <Map<String, dynamic>>[];
  final _notifications = <Map<String, dynamic>>[];
  final _staff = <Map<String, dynamic>>[];

  /// Joriy sessiya xodimniki bo'lsa — uning id'si (null — egasi).
  String? _staffId;
  var _settings = <String, dynamic>{
    'dealership_name': 'Demo Avto',
    'accountant_phone': '',
    'reminder_enabled': true,
    'reminder_time': '09:00',
  };
  var _user = <String, dynamic>{'name': 'Demo Diler', 'phone': '+998901234567'};
  late final _photos = DemoCarPhotos(newId: _id, ok: _ok, fail: _fail, carExists: (id) => _byId(_cars, id) != null);

  // ---------------------------------------------------------------- yordamchilar

  String _id() {
    String h(int n) => List.generate(n, (_) => _rnd.nextInt(16).toRadixString(16)).join();
    return '${h(8)}-${h(4)}-4${h(3)}-a${h(3)}-${h(12)}';
  }

  String _ymd(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  DateTime _today() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  String _plateKey(String p) => p.replaceAll(RegExp(r'\s+'), '').toUpperCase();
  int _int(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;
  String _str(Object? v) => (v ?? '').toString();

  bool _isPurchase(Map<String, dynamic> e) => _str(e['title']).trim().toLowerCase() == purchaseExpenseTitle.toLowerCase();

  Map<String, dynamic>? _byId(List<Map<String, dynamic>> list, String id) {
    for (final m in list) {
      if (m['id'] == id) return m;
    }
    return null;
  }

  /// Mashina javobi — backend v3 bilan bir xil: `purchase_price`, `expenses_total`, `cost_total` (= `total_expenses`,
  /// olingan narx bilan), `profit` (faqat sotilgan va olingan narxi kiritilganda), `created_by`, `sale.sold_by`.
  Map<String, dynamic> _carJson(Map<String, dynamic> c) {
    final mine = _expenses.where((e) => e['car_id'] == c['id']);
    final purchase = mine.where(_isPurchase).fold<int>(0, (a, e) => a + _int(e['amount']));
    final extra = mine.where((e) => !_isPurchase(e)).fold<int>(0, (a, e) => a + _int(e['amount']));
    final sold = c['status'] == 'sold';
    final s = sold ? _sales.where((s) => s['car_id'] == c['id'] && s['status'] != 'cancelled').lastOrNull : null;
    final sale = s == null ? null : _saleJson(s);
    return {
      'created_by': null,
      ...c,
      'purchase_price': purchase,
      'expenses_total': extra,
      'cost_total': purchase + extra,
      'total_expenses': purchase + extra,
      'profit': sale != null && purchase > 0 ? _int(sale['price']) - purchase - extra : null,
      'sale': sale == null
          ? null
          : {
              'id': sale['id'],
              'type': sale['type'],
              'price': sale['price'],
              'sale_date': sale['sale_date'],
              'buyer_name': sale['buyer_name'],
              'status': sale['status'],
              'sold_by': sale['created_by'],
            },
      ..._photos.cover(_str(c['id'])),
    };
  }

  int _paid(String saleId) =>
      _payments.where((p) => p['sale_id'] == saleId && p['is_voided'] != true).fold<int>(0, (a, p) => a + _int(p['amount']));

  Map<String, dynamic> _saleJson(Map<String, dynamic> s) {
    final car = _byId(_cars, _str(s['car_id']));
    final status = s['status'] == 'cancelled' ? 'cancelled' : (_paid(_str(s['id'])) >= _int(s['price']) ? 'closed' : 'active');
    return {
      'created_by': null,
      'public_link': null,
      ...s,
      'status': status,
      'car': car == null ? null : {'id': car['id'], 'model': car['model'], 'plate': car['plate'], 'year': car['year']},
    };
  }

  // ---------------------------------------------------------------- javoblar

  ResponseBody _ok(Object? data, [int status = 200]) =>
      _body({'success': true, 'message': 'Muvaffaqiyatli bajarildi', 'data': data}, status);

  ResponseBody _fail(int status, String message, {String? code}) => _body({
    'success': false,
    'message': message,
    'data': null,
    'error': {'code': code ?? 'ERROR', 'details': <String>[]},
  }, status);

  ResponseBody _body(Object body, int status) => ResponseBody.fromString(
    jsonEncode(body),
    status,
    headers: {
      Headers.contentTypeHeader: ['application/json; charset=utf-8'],
    },
  );

  Map<String, dynamic> _map(Object? data) => data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    final method = options.method.toUpperCase();
    final path = options.path.split('?').first.replaceFirst(RegExp(r'/+$'), '');
    final q = options.queryParameters;
    final body = _map(options.data);
    try {
      if (_photos.handles(path)) return await _photos.handle(method, path, options.data);
      return _route(method, path, q, body, options.data is FormData);
    } catch (e) {
      return _fail(500, 'Demo rejimda xatolik: $e');
    }
  }

  ResponseBody _route(String method, String path, Map<String, dynamic> q, Map<String, dynamic> body, bool isForm) {
    RegExpMatch? m(String pattern) => _match(path, pattern);

    // ---- Auth
    if (path == '/auth/login' && method == 'POST') {
      final pin = _str(body['password']);
      if (pin.length < 4) return _fail(401, 'Telefon raqam yoki parol noto‘g‘ri');
      final staff = _staffLogin(body);
      if (staff != null) return staff;
      _user = {..._user, 'phone': _str(body['phone']).isEmpty ? _user['phone'] : _str(body['phone'])};
      return _ok({..._authUser(), 'access_token': 'demo-access', 'refresh_token': 'demo-refresh', 'expires_in': 86400});
    }
    if (path == '/auth/refresh' && method == 'POST') {
      return _ok({'access_token': 'demo-access', 'refresh_token': 'demo-refresh', 'expires_in': 86400});
    }
    if (path == '/auth/me') return _ok(_authUser());
    if (path == '/auth/logout') {
      _staffId = null;
      return _ok(null);
    }
    if (path == '/auth/change-password') return _ok({'message': 'Parol o‘zgartirildi'});

    final denied = _staffGuard(method, path);
    if (denied != null) return denied;

    // ---- Sozlamalar, qurilmalar
    if (path == '/settings') {
      if (method == 'PUT') {
        _settings = {..._settings, ...body};
        if (body['dealership_name'] != null) _user = {..._user};
      }
      return _ok(_settings);
    }
    if (path == '/devices' || path.startsWith('/devices/')) return _ok(null);

    // ---- Bildirishnomalar
    if (path == '/notifications' && method == 'GET') return _ok(_notifications.reversed.toList());
    if (path == '/notifications/unread-count') return _ok({'unread_count': _notifications.where((n) => n['is_read'] != true).length});
    if (path == '/notifications/read-all') {
      for (final n in _notifications) {
        n['is_read'] = true;
      }
      return _ok(null);
    }
    final nr = m('/notifications/([^/]+)/read');
    if (nr != null) {
      _byId(_notifications, nr.group(1)!)?['is_read'] = true;
      return _ok(null);
    }

    final hit =
        _staffRoutes(method, path, body) ??
        _publicLinkRoutes(method, path) ??
        _carRoutes(method, path, q, body) ??
        _overheadRoutes(method, path, body) ??
        _saleRoutes(method, path, body) ??
        _paymentRoutes(method, path, q, body) ??
        _reportRoutes(method, path, q);
    if (hit != null) return hit;

    if (path == '/clients' || path == '/debtors') return _ok(<Object>[]);
    return _fail(404, 'Demo rejimda bu yo‘l yo‘q: $method $path');
  }

  RegExpMatch? _match(String path, String pattern) => RegExp('^$pattern\$').firstMatch(path);

  Map<String, dynamic> _authUser() =>
      _staffUser() ??
      {
        'id': _userId,
        'name': _user['name'],
        'phone': _user['phone'],
        'role': 'owner',
        'dealership_id': _userId,
        'dealership_name': _settings['dealership_name'],
      };

  late final String _userId = _id();
}
