part of 'demo_adapter.dart';

/// Demo "server": xodimlar (v2), xodim cheklovlari va mijozga ochiq qarz havolasi.
///
/// Sinov xodimi: telefon `90 111 22 33`, PIN `1111` (vebdagi mock bilan bir xil). Boshqa raqam — egasi.
extension _DemoStaff on DemoAdapter {
  static const _forbidden = 'Bu amal faqat salon egasiga ruxsat etilgan';

  bool get _isStaff => _staffId != null;

  /// Faol (bloklanmagan) xodimlar soni.

  String _phoneKey(Object? v) {
    final d = _str(v).replaceAll(RegExp(r'\D'), '');
    return d.length > 9 ? d.substring(d.length - 9) : d;
  }

  void _seedStaff() {
    _staff.add({
      'id': _id(),
      'name': 'Sardor',
      'phone': '+998901112233',
      'position': 'Menejer',
      'pin': '1111',
      'is_active': true,
      'last_login_at': null,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Map<String, dynamic> _staffJson(Map<String, dynamic> s) => {
    for (final e in s.entries)
      if (e.key != 'pin') e.key: e.value,
  };

  /// Login: xodim raqami bo'lsa — xodim sessiyasi (`null` — egasi sifatida davom etiladi).
  ResponseBody? _staffLogin(Map<String, dynamic> body) {
    final key = _phoneKey(body['phone']);
    final s = _staff.where((e) => _phoneKey(e['phone']) == key).firstOrNull;
    _staffId = null;
    if (s == null) return null;
    if (_str(body['password']) != _str(s['pin'])) return _fail(401, 'Telefon raqam yoki parol noto‘g‘ri', code: 'INVALID_CREDENTIALS');
    if (s['is_active'] != true) return _fail(403, 'Hisobingiz bloklangan. Salon egasiga murojaat qiling', code: 'STAFF_BLOCKED');
    _staffId = _str(s['id']);
    s['last_login_at'] = DateTime.now().toIso8601String();
    return _ok({..._authUser(), 'access_token': 'demo-access', 'refresh_token': 'demo-refresh', 'expires_in': 86400});
  }

  /// Xodim profili (`/auth/login`, `/auth/me`); egasida null.
  Map<String, dynamic>? _staffUser() {
    final s = _isStaff ? _byId(_staff, _staffId!) : null;
    if (s == null) return null;
    return {
      'id': s['id'],
      'name': s['name'],
      'phone': s['phone'],
      'role': 'staff',
      'position': s['position'],
      'dealership_id': _userId,
      'dealership_name': _settings['dealership_name'],
    };
  }

  /// Kim kiritgani: `{id, name}`.
  Map<String, dynamic> _creator() =>
      _isStaff ? {'id': _staffId, 'name': _byId(_staff, _staffId!)?['name']} : {'id': _userId, 'name': _user['name']};

  /// Xodim tokeni bilan taqiqlangan yo'llar → `403 FORBIDDEN_FOR_STAFF` (backenddagi ro'yxat).
  ResponseBody? _staffGuard(String method, String path) {
    if (!_isStaff) return null;
    final denied =
        path.startsWith('/reports/cash') ||
        path.startsWith('/reports/profit') ||
        path.startsWith('/reports/today-payments') ||
        path.startsWith('/reports/month') ||
        path.startsWith('/overheads') ||
        path == '/settings' ||
        path.startsWith('/staff') ||
        path == '/sales/legacy' ||
        _match(path, '/sales/([^/]+)/cancel') != null ||
        _match(path, '/payments/([^/]+)/void') != null ||
        (method == 'DELETE' && (_match(path, '/cars/([^/]+)') != null || _match(path, '/expenses/([^/]+)') != null));
    return denied ? _fail(403, _forbidden, code: 'FORBIDDEN_FOR_STAFF') : null;
  }

  /// `/staff` (faqat egasi; xodimga [_staffGuard] 403 qaytaradi).
  ResponseBody? _staffRoutes(String method, String path, Map<String, dynamic> body) {
    if (path == '/staff' && method == 'GET') return _ok(_staff.map(_staffJson).toList());
    if (path == '/staff' && method == 'POST') {
      final key = _phoneKey(body['phone']);
      if (key == _phoneKey(_user['phone']) || _staff.any((e) => _phoneKey(e['phone']) == key)) {
        return _fail(409, 'Bu telefon raqam allaqachon ro‘yxatdan o‘tgan', code: 'PHONE_ALREADY_EXISTS');
      }
      final s = {
        'id': _id(),
        'name': _str(body['name']).trim(),
        'phone': '+998$key',
        'position': _str(body['position']).trim(),
        'pin': _str(body['pin']),
        'is_active': true,
        'last_login_at': null,
        'created_at': DateTime.now().toIso8601String(),
      };
      _staff.add(s);
      return _ok(_staffJson(s), 201);
    }
    final reset = _match(path, '/staff/([^/]+)/reset-pin');
    if (reset != null) {
      final s = _byId(_staff, reset.group(1)!);
      if (s == null) return _fail(404, 'Xodim topilmadi');
      s['pin'] = _str(body['pin']);
      return _ok({'ok': true});
    }
    final one = _match(path, '/staff/([^/]+)');
    if (one != null && method == 'PATCH') {
      final s = _byId(_staff, one.group(1)!);
      if (s == null) return _fail(404, 'Xodim topilmadi');
      for (final k in const ['name', 'position', 'is_active']) {
        if (body.containsKey(k)) s[k] = body[k];
      }
      return _ok(_staffJson(s));
    }
    if (one != null && method == 'DELETE') {
      final s = _byId(_staff, one.group(1)!);
      if (s == null) return _fail(404, 'Xodim topilmadi');
      _staff.remove(s);
      return _ok({'deleted': true});
    }
    return null;
  }

  /// `POST/DELETE /sales/:id/public-link`.
  ResponseBody? _publicLinkRoutes(String method, String path) {
    final link = _match(path, '/sales/([^/]+)/public-link');
    if (link == null) return null;
    final s = _byId(_sales, link.group(1)!);
    if (s == null) return _fail(404, 'Sotuv topilmadi');
    if (method == 'DELETE') {
      s['public_link'] = null;
      return _ok({'ok': true});
    }
    if (s['status'] == 'cancelled') return _fail(409, 'Sotuv bekor qilingan', code: 'SALE_CANCELLED');
    final current = s['public_link'];
    if (current is Map) return _ok(current);
    String h(int n) => List.generate(n, (_) => _rnd.nextInt(36).toRadixString(36)).join();
    final created = {'token': h(40), 'created_at': DateTime.now().toIso8601String()};
    s['public_link'] = created;
    return _ok(created, 201);
  }
}
