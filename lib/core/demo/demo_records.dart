part of 'demo_adapter.dart';

/// Demo "server"ning yozuv yaratuvchilari (mashina, xarajat, sotuv, to'lov) va namunaviy ma'lumot.
extension _DemoRecords on DemoAdapter {
  Map<String, dynamic> _addPayment(
    String saleId, {
    required int amount,
    required DateTime date,
    required String kind,
    String method = 'cash',
    String note = '',
  }) {
    _receipt++;
    final p = {
      'id': _id(),
      'sale_id': saleId,
      'date': _ymd(date),
      'amount': amount,
      'kind': kind,
      'method': method,
      'note': note,
      'contract_amount': null,
      'receipt_number': 'KVT-${_receipt.toString().padLeft(6, '0')}',
      'is_voided': false,
      'void_reason': '',
      'voided_at': null,
      'created_at': DateTime.now().toIso8601String(),
    };
    _payments.add(p);
    return p;
  }

  Map<String, dynamic> _car(
    String model,
    int year,
    String plate, {
    required int price,
    required int purchase,
    required DateTime arrived,
    String sellerName = '',
    String sellerPhone = '',
    String color = '',
    int? mileage,
  }) {
    final c = {
      'id': _id(),
      'model': model,
      'year': year,
      'plate': _plateKey(plate),
      'price': price,
      'status': 'stock',
      'note': '',
      'seller_name': sellerName,
      'seller_phone': sellerPhone,
      'seller_passport': '',
      'seller_pinfl': '',
      'seller_passport_photo': '',
      'seller_passport_photo_back': '',
      'color': color,
      'mileage': mileage,
      'created_at': arrived.toIso8601String(),
    };
    _cars.add(c);
    _expenses.add({'id': _id(), 'car_id': c['id'], 'date': _ymd(arrived), 'title': purchaseExpenseTitle, 'amount': purchase});
    return c;
  }

  void _expense(Map<String, dynamic> car, String title, int amount, DateTime date) =>
      _expenses.add({'id': _id(), 'car_id': car['id'], 'date': _ymd(date), 'title': title, 'amount': amount});

  Map<String, dynamic> _sell(
    Map<String, dynamic> car, {
    required String buyer,
    required String phone,
    required DateTime date,
    required int price,
    int down = 0,
    int months = 0,
    DateTime? firstDue,
    int? actualDown,
    String note = '',
    String passportNumber = '',
    String pinfl = '',
  }) {
    final plan = months > 0;
    final financed = plan ? price - down : 0;
    final monthly = plan ? financed ~/ months : 0;
    final last = plan ? financed - monthly * (months - 1) : 0;
    final s = {
      'id': _id(),
      'car_id': car['id'],
      'buyer_name': buyer,
      'buyer_phone': phone,
      'passport_photo': '',
      'passport_photo_back': '',
      'passport_pinfl': pinfl,
      'passport_number': passportNumber,
      'type': plan ? 'plan' : 'cash',
      'sale_date': _ymd(date),
      'price': price,
      'down_payment': plan ? down : price,
      'actual_down_payment': plan ? (actualDown ?? down) : null,
      'months': months,
      'first_due_date': plan && firstDue != null ? _ymd(firstDue) : null,
      'monthly_payment': monthly,
      'last_payment': last,
      'financed': financed,
      'note': note,
      'status': 'active',
      'is_legacy': false,
      'schedule': const [],
      'created_at': date.toIso8601String(),
    };
    _sales.add(s);
    car['status'] = 'sold';
    final first = plan ? (actualDown ?? down) : price;
    if (first > 0) _addPayment(_str(s['id']), amount: first, date: date, kind: plan ? 'down' : 'cash');
    return s;
  }

  void _seed() {
    final t = _today();
    DateTime ago(int d) => t.subtract(Duration(days: d));
    DateTime ahead(int d) => t.add(Duration(days: d));

    final lacetti = _car(
      'Lacetti',
      2021,
      '01 A 111 AA',
      price: 10000,
      purchase: 8500,
      arrived: ago(34),
      sellerName: 'Karim Tursunov',
      sellerPhone: '+998901112233',
      color: 'Oq',
      mileage: 64000,
    );
    _sell(lacetti, buyer: 'Sardor Aliyev', phone: '+998935551122', date: ago(20), price: 10000);

    final onix = _car(
      'Onix',
      2022,
      '01 B 222 BB',
      price: 14000,
      purchase: 11500,
      arrived: ago(75),
      sellerName: 'Anvar Rahimov',
      sellerPhone: '+998909998877',
      color: 'Qora',
    );
    _expense(onix, 'Hujjat rasmiylashtirish', 100, ago(72));
    final onixSale = _sell(
      onix,
      buyer: 'Bobur Karimov',
      phone: '+998935556677',
      date: ago(60),
      price: 14000,
      down: 4000,
      months: 6,
      firstDue: ago(30),
      passportNumber: 'AA1234567',
      pinfl: '12345678901234',
    );
    _addPayment(_str(onixSale['id']), amount: 1666, date: ago(30), kind: 'installment');
    _addPayment(_str(onixSale['id']), amount: 1666, date: ago(1), kind: 'installment');

    final cobalt = _car(
      'Cobalt',
      2023,
      '01 C 333 CC',
      price: 12000,
      purchase: 9800,
      arrived: ago(20),
      sellerName: 'Ali Valiyev',
      sellerPhone: '+998901112244',
    );
    _expense(cobalt, 'Ta‘mir', 200, ago(18));
    _sell(cobalt, buyer: 'Jasur Ergashev', phone: '+998977771122', date: ago(5), price: 12000, down: 3000, months: 6, firstDue: ahead(25));

    final gentra = _car('Gentra', 2020, '01 D 444 DD', price: 13000, purchase: 10200, arrived: ago(90));
    _expense(gentra, 'Bo‘yoq ishlari', 350, ago(85));
    final gentraSale = _sell(
      gentra,
      buyer: 'Otabek Sodiqov',
      phone: '+998941234567',
      date: ago(70),
      price: 13000,
      down: 3000,
      months: 5,
      firstDue: ago(40),
    );
    _addPayment(_str(gentraSale['id']), amount: 1200, date: ago(38), kind: 'installment');

    final damas = _car(
      'Damas',
      2019,
      '01 E 555 EE',
      price: 6000,
      purchase: 4500,
      arrived: ago(9),
      sellerName: 'Rustam Qodirov',
      sellerPhone: '+998901230000',
    );
    _expense(damas, 'Yuvish', 30, ago(8));
    _car('Labo', 2021, '01 F 666 FF', price: 7000, purchase: 5200, arrived: ago(3));

    _overheads
      ..add({
        'id': _id(),
        'date': _ymd(DateTime(t.year, t.month, 1)),
        'category': 'Ijara',
        'note': 'ofis',
        'amount': 400,
        'created_at': DateTime.now().toIso8601String(),
      })
      ..add({
        'id': _id(),
        'date': _ymd(ago(3)),
        'category': 'Reklama',
        'note': 'Instagram',
        'amount': 100,
        'created_at': DateTime.now().toIso8601String(),
      });

    _notifications
      ..add({
        'id': _id(),
        'title': 'To‘lov kechikdi',
        'body': 'Otabek Sodiqov — Gentra bo‘yicha oylik to‘lov muddati o‘tgan',
        'type': 'overdue',
        'is_read': false,
        'sale_id': gentraSale['id'],
        'created_at': DateTime.now().subtract(const Duration(hours: 3)).toIso8601String(),
      })
      ..add({
        'id': _id(),
        'title': 'Yangi to‘lov',
        'body': 'Bobur Karimov — Onix: \$1 666 qabul qilindi',
        'type': 'payment',
        'is_read': true,
        'sale_id': onixSale['id'],
        'created_at': DateTime.now().subtract(const Duration(days: 1)).toIso8601String(),
      });
  }
}
