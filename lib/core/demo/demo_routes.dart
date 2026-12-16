part of 'demo_adapter.dart';

/// Demo "server"ning ma'lumot yo'llari. Har biri yo'l mos kelmasa `null` qaytaradi.
extension _DemoRoutes on DemoAdapter {
  /// Mashinalar va ularning xarajatlari.
  ResponseBody? _carRoutes(String method, String path, Map<String, dynamic> q, Map<String, dynamic> body) {
    RegExpMatch? m(String pattern) => _match(path, pattern);

    if (path == '/cars' && method == 'GET') {
      final status = _str(q['status']);
      final list = _cars.where((c) => status.isEmpty || status == 'all' || c['status'] == status).map(_carJson).toList();
      return _ok(list.reversed.toList());
    }
    if (path == '/cars' && method == 'POST') {
      final plate = _plateKey(_str(body['plate']));
      if (plate.isNotEmpty && _cars.any((c) => c['plate'] == plate)) {
        return _fail(409, 'Bu davlat raqami bilan mashina allaqachon bor', code: 'PLATE_EXISTS');
      }
      final c = _car(
        _str(body['model']),
        _int(body['year']),
        plate,
        price: _int(body['price']),
        purchase: 0,
        arrived: DateTime.now(),
        sellerName: _str(body['seller_name']),
        sellerPhone: _str(body['seller_phone']),
      );
      // Olingan narxi hali yo'q: bo'sh "olingan narxi" yozuvi qo'shilmaydi.
      _expenses.removeWhere((e) => e['car_id'] == c['id'] && _isPurchase(e) && _int(e['amount']) == 0);
      c['created_by'] = _creator();
      c['seller_passport'] = _str(body['seller_passport']);
      c['seller_pinfl'] = _str(body['seller_pinfl']);
      c['color'] = _str(body['color']);
      c['mileage'] = body['mileage'] is num ? _int(body['mileage']) : null;
      return _ok(_carJson(c), 201);
    }
    final carPhoto = m('/cars/([^/]+)/passport-photo(-back)?');
    if (carPhoto != null) return _ok({'url': ''});
    final carExp = m('/cars/([^/]+)/expenses');
    if (carExp != null) {
      final id = carExp.group(1)!;
      if (method == 'POST') {
        _expenses.add({
          'id': _id(),
          'car_id': id,
          'date': _str(body['date']),
          'title': _str(body['title']),
          'amount': _int(body['amount']),
        });
        return _ok(null, 201);
      }
      // v3: xodim ham "Mashina olingan narxi" yozuvini ko'radi.
      final list = _expenses
          .where((e) => e['car_id'] == id)
          .map((e) => {'id': e['id'], 'date': e['date'], 'title': e['title'], 'amount': e['amount']})
          .toList();
      return _ok(list);
    }
    final car = m('/cars/([^/]+)');
    if (car != null) {
      final c = _byId(_cars, car.group(1)!);
      if (c == null) return _fail(404, 'Mashina topilmadi', code: 'CAR_NOT_FOUND');
      if (method == 'DELETE') {
        if (c['status'] == 'sold') return _fail(409, 'Sotilgan mashinani o‘chirib bo‘lmaydi');
        _cars.remove(c);
        _expenses.removeWhere((e) => e['car_id'] == c['id']);
        _photos.removeCar(_str(c['id']));
        return _ok(null);
      }
      if (method == 'PUT') {
        for (final k in const [
          'model',
          'year',
          'plate',
          'price',
          'seller_name',
          'seller_phone',
          'seller_passport',
          'seller_pinfl',
          'color',
          'mileage',
        ]) {
          if (body.containsKey(k)) c[k] = k == 'plate' ? _plateKey(_str(body[k])) : body[k];
        }
      }
      return _ok(_carJson(c));
    }
    final exp = m('/expenses/([^/]+)');
    if (exp != null && method == 'DELETE') {
      _expenses.removeWhere((e) => e['id'] == exp.group(1));
      return _ok(null);
    }
    return null;
  }

  /// Umumiy xarajatlar.
  ResponseBody? _overheadRoutes(String method, String path, Map<String, dynamic> body) {
    RegExpMatch? m(String pattern) => _match(path, pattern);

    if (path == '/overheads' && method == 'GET') return _ok(_overheads.reversed.toList());
    if (path == '/overheads' && method == 'POST') {
      final o = {
        'id': _id(),
        'date': _str(body['date']),
        'category': _str(body['category']),
        'note': _str(body['note']),
        'amount': _int(body['amount']),
        'created_at': DateTime.now().toIso8601String(),
      };
      _overheads.add(o);
      return _ok(o, 201);
    }
    final oh = m('/overheads/([^/]+)');
    if (oh != null && method == 'DELETE') {
      final before = _overheads.length;
      _overheads.removeWhere((o) => o['id'] == oh.group(1));
      return before == _overheads.length ? _fail(404, 'Xarajat topilmadi') : _ok(null);
    }
    return null;
  }

  /// Sotuvlar va ularning to'lovlari.
  ResponseBody? _saleRoutes(String method, String path, Map<String, dynamic> body) {
    RegExpMatch? m(String pattern) => _match(path, pattern);

    if (path == '/sales' && method == 'GET') return _ok(_sales.reversed.map(_saleJson).toList());
    if (path == '/sales' && method == 'POST') {
      final c = _byId(_cars, _str(body['car_id']));
      if (c == null) return _fail(404, 'Mashina topilmadi', code: 'CAR_NOT_FOUND');
      if (c['status'] == 'sold') return _fail(409, 'Bu mashina allaqachon sotilgan', code: 'CAR_ALREADY_SOLD');
      final plan = _str(body['type']) == 'plan';
      final price = _int(body['price']);
      final months = plan ? _int(body['months']) : 0;
      if (price <= 0) return _fail(422, 'Sotuv narxi noto‘g‘ri');
      if (plan && months <= 0) return _fail(422, 'Muddat (oy) kiritilmagan');
      final date = DateTime.tryParse(_str(body['sale_date'])) ?? _today();
      final s = _sell(
        c,
        buyer: _str(body['buyer_name']),
        phone: _str(body['buyer_phone']),
        date: date,
        price: price,
        down: _int(body['down_payment']),
        months: months,
        firstDue: DateTime.tryParse(_str(body['first_due_date'])),
        actualDown: body['actual_down_payment'] == null ? null : _int(body['actual_down_payment']),
        note: _str(body['note']),
        passportNumber: _str(body['passport_number']),
        pinfl: _str(body['passport_pinfl']),
      );
      s['created_by'] = _creator();
      for (final p in _payments.where((p) => p['sale_id'] == s['id'])) {
        p['created_by'] = _creator();
      }
      return _ok(_saleJson(s), 201);
    }
    if (path == '/sales/preview') return _ok(null);
    final salePhoto = m('/sales/([^/]+)/passport-photo(-back)?');
    if (salePhoto != null) return _ok({'passport_photo': '', 'passport_photo_back': ''});
    final salePass = m('/sales/([^/]+)/passport');
    if (salePass != null) {
      final s = _byId(_sales, salePass.group(1)!);
      if (s == null) return _fail(404, 'Sotuv topilmadi');
      s['passport_number'] = _str(body['passport_number']);
      s['passport_pinfl'] = _str(body['passport_pinfl']);
      return _ok(_saleJson(s));
    }
    final saleCancel = m('/sales/([^/]+)/cancel');
    if (saleCancel != null) {
      final s = _byId(_sales, saleCancel.group(1)!);
      if (s == null) return _fail(404, 'Sotuv topilmadi');
      if (_str(body['reason']).trim().length < 3) return _fail(422, 'Bekor qilish sababini yozing');
      // M-1 (server kabi): qaytarilgan summa bekor qilingan kuni chiqim, to'langanning qolgani ushlab qolinadi.
      final paid = _paid(_str(s['id']));
      final refund = body['refund_amount'] == null ? null : _int(body['refund_amount']);
      if (refund != null && (refund < 0 || refund > paid)) {
        return _fail(422, 'Qaytariladigan summa to‘langanidan ko‘p (to‘langan: \$$paid)');
      }
      s['status'] = 'cancelled';
      if (refund != null) {
        s['refund_amount'] = refund;
        s['cancel'] = {
          'refund_amount': refund,
          'refund_date': _ymd(_today()),
          'kept_amount': paid - refund,
          'reason': _str(body['reason']).trim(),
          'by': _str(_user['name']),
        };
      }
      final c = _byId(_cars, _str(s['car_id']));
      if (c != null) c['status'] = 'stock';
      return _ok(_saleJson(s));
    }
    final salePays = m('/sales/([^/]+)/payments');
    if (salePays != null) {
      final id = salePays.group(1)!;
      final s = _byId(_sales, id);
      if (s == null) return _fail(404, 'Sotuv topilmadi');
      if (method == 'POST') {
        final amount = _int(body['amount']);
        if (amount <= 0) return _fail(422, 'Summa noto‘g‘ri');
        if (s['status'] == 'cancelled') return _fail(409, 'Sotuv bekor qilingan');
        final left = _int(s['price']) - _paid(id);
        if (amount > left) return _fail(422, 'To‘lov summasi qoldiqdan ko‘p (qoldiq: \$$left)');
        final p = _addPayment(
          id,
          amount: amount,
          date: DateTime.tryParse(_str(body['date'])) ?? _today(),
          kind: 'installment',
          method: _str(body['method']).isEmpty ? 'cash' : _str(body['method']),
          note: _str(body['note']),
        );
        p['created_by'] = _creator();
        return _ok({'payment': p}, 201);
      }
      return _ok(_payments.where((p) => p['sale_id'] == id).toList());
    }
    final sale = m('/sales/([^/]+)');
    if (sale != null) {
      final s = _byId(_sales, sale.group(1)!);
      return s == null ? _fail(404, 'Sotuv topilmadi') : _ok(_saleJson(s));
    }
    return null;
  }

  /// To'lovlar.
  ResponseBody? _paymentRoutes(String method, String path, Map<String, dynamic> q, Map<String, dynamic> body) {
    RegExpMatch? m(String pattern) => _match(path, pattern);

    if (path == '/payments' && method == 'GET') {
      final from = _str(q['from']);
      final to = _str(q['to']);
      final list = _payments
          .where((p) => (from.isEmpty || _str(p['date']).compareTo(from) >= 0) && (to.isEmpty || _str(p['date']).compareTo(to) <= 0))
          .toList();
      return _ok(list);
    }
    final payVoid = m('/payments/([^/]+)/void');
    if (payVoid != null) {
      final p = _byId(_payments, payVoid.group(1)!);
      if (p == null) return _fail(404, 'To‘lov topilmadi');
      if (_str(body['reason']).trim().length < 3) return _fail(422, 'Bekor qilish sababini yozing');
      p['is_voided'] = true;
      p['void_reason'] = _str(body['reason']);
      p['voided_at'] = DateTime.now().toIso8601String();
      return _ok(p);
    }
    final payReceipt = m('/payments/([^/]+)/receipt');
    if (payReceipt != null) {
      final p = _byId(_payments, payReceipt.group(1)!);
      return p == null ? _fail(404, 'To‘lov topilmadi') : _ok(p);
    }
    return null;
  }
}
