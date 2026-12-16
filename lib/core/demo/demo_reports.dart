part of 'demo_adapter.dart';

/// Demo "server"ning hisobotlari: `GET /reports/profit` (BL-01) — backend `profit-report.ts` qoidalari bilan:
///  - davr sotuv sanasi bo'yicha (`from ≤ sana ≤ to`, berilmagan tomoni chegarasiz); bekor qilinganlar sotuvga kirmaydi;
///  - avvalgi (legacy) sotuvlar foydaga kirmaydi (`legacy_count`), kassaga kiradi;
///  - tannarx = olingan narx ("Mashina olingan narxi" yozuvlari) + boshqa xarajatlar; olingan narxi yo'q — `unknown_count`;
///  - kassa: bekor qilinmagan to'lovlar to'lov sanasi bo'yicha; qaytarilgani bekor qilingan kuni chiqim, ushlab qolingani
///    shu kuni sof foydaga qo'shiladi (M-1).
extension _DemoReports on DemoAdapter {
  ResponseBody? _reportRoutes(String method, String path, Map<String, dynamic> q) {
    if (path != '/reports/profit' || method != 'GET') return null;
    final from = _str(q['from']).trim();
    final to = _str(q['to']).trim();
    if (from.isNotEmpty && to.isNotEmpty && from.compareTo(to) > 0) {
      return _fail(400, 'from to dan keyin boʻlmasligi kerak', code: 'VALIDATION_ERROR');
    }
    return _ok(_profitReport(from, to));
  }

  Map<String, dynamic> _profitReport(String from, String to) {
    bool inRange(String d) => d.length >= 7 && (from.isEmpty || d.compareTo(from) >= 0) && (to.isEmpty || d.compareTo(to) <= 0);
    Map<String, int> zero() => {
      for (final k in const [
        'sales_count',
        'known_count',
        'revenue',
        'known_revenue',
        'purchase',
        'car_expenses',
        'overheads',
        'overheads_count',
        'cancel_kept',
        'cancel_count',
        'cash_received',
        'plan_received',
        'refunded',
      ])
        k: 0,
    };
    final months = <String, Map<String, int>>{};
    Map<String, int> at(String day) => months.putIfAbsent(day.substring(0, 7), zero);
    Map<String, int> bucket() => {'received': 0, 'refunded': 0, 'payments_count': 0, 'sold_count': 0};
    final cashSales = bucket();
    final planSales = bucket();
    var received = 0, paymentsCount = 0, refunded = 0, refundsCount = 0, legacy = 0;

    for (final s in _sales) {
      final cancelled = s['status'] == 'cancelled';
      final cashLike = s['type'] == 'cash' || _int(s['months']) <= 0;
      final b = cashLike ? cashSales : planSales;
      final date = _str(s['sale_date']);
      if (!cancelled && inRange(date)) {
        b['sold_count'] = b['sold_count']! + 1;
        if (s['is_legacy'] == true) {
          legacy++;
        } else {
          final m = at(date);
          final price = _int(s['price']);
          final mine = _expenses.where((e) => e['car_id'] == s['car_id']);
          final purchase = mine.where(_isPurchase).fold<int>(0, (a, e) => a + _int(e['amount']));
          final extra = mine.where((e) => !_isPurchase(e)).fold<int>(0, (a, e) => a + _int(e['amount']));
          m['sales_count'] = m['sales_count']! + 1;
          m['revenue'] = m['revenue']! + price;
          if (purchase > 0) {
            m['known_count'] = m['known_count']! + 1;
            m['known_revenue'] = m['known_revenue']! + price;
            m['purchase'] = m['purchase']! + purchase;
            m['car_expenses'] = m['car_expenses']! + extra;
          }
        }
      }
      for (final p in _payments.where((p) => p['sale_id'] == s['id'])) {
        final day = _str(p['date']);
        if (p['is_voided'] == true || !inRange(day)) continue;
        final a = p['contract_amount'] == null ? _int(p['amount']) : _int(p['contract_amount']);
        b['received'] = b['received']! + a;
        b['payments_count'] = b['payments_count']! + 1;
        received += a;
        paymentsCount++;
        final m = at(day);
        m[cashLike ? 'cash_received' : 'plan_received'] = m[cashLike ? 'cash_received' : 'plan_received']! + a;
      }
      final c = cancelled && s['cancel'] is Map ? s['cancel'] as Map : null;
      final refundDay = _str(c?['refund_date']);
      if (c != null && c['refund_amount'] != null && inRange(refundDay)) {
        final r = _int(c['refund_amount']);
        b['received'] = b['received']! - r;
        b['refunded'] = b['refunded']! + r;
        received -= r;
        refunded += r;
        if (r > 0) refundsCount++;
        final m = at(refundDay);
        m[cashLike ? 'cash_received' : 'plan_received'] = m[cashLike ? 'cash_received' : 'plan_received']! - r;
        m['refunded'] = m['refunded']! + r;
        m['cancel_kept'] = m['cancel_kept']! + _int(c['kept_amount']);
        m['cancel_count'] = m['cancel_count']! + 1;
      }
    }
    for (final o in _overheads) {
      final day = _str(o['date']);
      if (!inRange(day)) continue;
      final m = at(day);
      m['overheads'] = m['overheads']! + _int(o['amount']);
      m['overheads_count'] = m['overheads_count']! + 1;
    }

    // Hosila maydonlar (backend `finish` bilan bir xil).
    Map<String, dynamic> figures(Map<String, int> f) {
      final cost = f['purchase']! + f['car_expenses']!;
      final gross = f['known_revenue']! - cost;
      return {
        'sales_count': f['sales_count'],
        'known_count': f['known_count'],
        'unknown_count': f['sales_count']! - f['known_count']!,
        'revenue': f['revenue'],
        'known_revenue': f['known_revenue'],
        'purchase': f['purchase'],
        'car_expenses': f['car_expenses'],
        'cost': cost,
        'gross_profit': gross,
        'overheads': f['overheads'],
        'overheads_count': f['overheads_count'],
        'expenses_total': f['car_expenses']! + f['overheads']!,
        'cancel_kept': f['cancel_kept'],
        'cancel_count': f['cancel_count'],
        'net_profit': gross - f['overheads']! + f['cancel_kept']!,
      };
    }

    final keys = months.keys.toList()..sort();
    final total = zero();
    for (final m in months.values) {
      for (final k in total.keys) {
        total[k] = total[k]! + m[k]!;
      }
    }
    var stockAmount = 0, stockCars = 0;
    for (final car in _cars.where((c) => c['status'] == 'stock')) {
      final extra = _expenses.where((e) => e['car_id'] == car['id'] && !_isPurchase(e)).fold<int>(0, (a, e) => a + _int(e['amount']));
      stockAmount += extra;
      if (extra > 0) stockCars++;
    }
    return {
      'from': from.isEmpty ? null : from,
      'to': to.isEmpty ? null : to,
      'currency': 'USD',
      ...figures(total),
      'legacy_count': legacy,
      'cash': {
        'received': received,
        'payments_count': paymentsCount,
        'refunded': refunded,
        'refunds_count': refundsCount,
        'cash_sales': cashSales,
        'plan_sales': planSales,
      },
      'stock_expenses': {'amount': stockAmount, 'cars_count': stockCars},
      'by_month': [
        for (final k in keys)
          {
            'month': k,
            ...figures(months[k]!),
            'cash_received': months[k]!['cash_received'],
            'plan_received': months[k]!['plan_received'],
            'refunded': months[k]!['refunded'],
          },
      ],
    };
  }
}
