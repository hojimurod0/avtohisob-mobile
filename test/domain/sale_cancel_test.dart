import 'package:avtohisob/core/utils/dates.dart';
import 'package:avtohisob/features/costs/domain/logic/costs.dart';
import 'package:avtohisob/features/reports/domain/logic/reports_summary.dart';
import 'package:avtohisob/features/sales/data/models/sale_dto.dart';
import 'package:avtohisob/features/sales/domain/entities/payment.dart';
import 'package:avtohisob/features/sales/domain/entities/sale.dart';
import 'package:avtohisob/features/sales/domain/logic/sale_cancel.dart';
import 'package:avtohisob/features/sales/domain/usecases/sales_usecases.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fakes.dart';

// M-1 (audit misoli): jami to'langan $8 000, mijozga $6 500 qaytarildi, $1 500 ushlab qolindi.
void main() {
  group('Qaytarilgan summa', () {
    test('0 … to‘langan; manfiy, bo‘sh va ortig‘i — xato', () {
      expect(refundError(8000, 8000), isNull);
      expect(refundError(8000, 0), isNull);
      expect(refundError(8000, 6500), isNull);
      expect(refundError(8000, 8001), contains('oshmasin'));
      expect(refundError(8000, -1), isNotNull);
      expect(refundError(8000, null), isNotNull);
      expect(keptOf(8000, 6500), 1500);
      expect(keptOf(8000, 9000), 0);
    });

    test('qator: "Bekor qilingan · qaytarildi … · ushlab qolindi …"', () {
      expect(cancelLine(6500, 1500), 'Bekor qilingan · qaytarildi \$6 500 · ushlab qolindi \$1 500');
      expect(cancelLine(null, 0), 'Bekor qilingan');
    });
  });

  group('CancelSale', () {
    late FakeStore store;
    late FakePhotos photos;
    setUp(() {
      store = FakeStore();
      photos = FakePhotos();
    });

    Future<int> sell({bool legacy = false}) async {
      final carId = await store.addCar(testCar());
      final id = await SellCar(store, store)(
        SaleDraft(carId: carId, buyerName: 'Test', type: SaleType.cash, saleDate: today(), price: 8000),
      );
      if (legacy) {
        final i = store.sales.indexWhere((s) => s.id == id);
        final s = store.sales[i];
        store.sales[i] = Sale(
          id: s.id,
          carId: s.carId,
          buyerName: s.buyerName,
          type: s.type,
          saleDate: s.saleDate,
          price: s.price,
          downPayment: s.downPayment,
          createdAt: s.createdAt,
          isLegacy: true,
        );
      }
      return id;
    }

    test('qaytarilgan summa serverga yuboriladi', () async {
      final id = await sell();
      await CancelSale(store, photos)(id, refundAmount: 6500, reason: 'Mijoz qaytardi');
      expect(store.lastCancelRefund, 6500);
    });

    test('avvalgi sotuv (O-1) — summa yuborilmaydi', () async {
      final id = await sell(legacy: true);
      await CancelSale(store, photos)(id, refundAmount: 6500);
      expect(store.lastCancelRefund, isNull);
    });
  });

  // Audit misoli: iyulda $12 000 nasiya, jami to'langan $8 000, 10.12 da $6 500 qaytarildi, $1 500 ushlab qolindi.
  final cancelledSale = Sale(
    id: 7,
    carId: 1,
    buyerName: 'Ali',
    type: SaleType.plan,
    saleDate: DateTime(2026, 7, 5),
    price: 12000,
    downPayment: 4000,
    months: 8,
    monthlyPayment: 1000,
    lastPayment: 1000,
    financed: 8000,
    createdAt: DateTime(2026, 7, 5),
    cancel: SaleCancel(refundAmount: 6500, refundDate: DateTime(2026, 12, 10), keptAmount: 1500, reason: 'Mijoz qaytardi', by: 'Egasi'),
  );
  final pays = [
    Payment(id: 1, saleId: 7, amount: 4000, date: DateTime(2026, 7, 5), kind: PaymentKind.down),
    for (var m = 8; m <= 11; m++) Payment(id: m, saleId: 7, amount: 1000, date: DateTime(2026, m, 5), kind: PaymentKind.installment),
  ];

  group('Bekor qilingan sotuv: server javobi', () {
    test('cancel bloki o‘qiladi; eski server — summasiz bekor qilingan', () {
      final base = {'id': 7, 'car_id': 1, 'buyer_name': 'Ali', 'type': 'plan', 'sale_date': '2026-07-05', 'price': 12000};
      final s = SaleDto.fromJson({
        ...base,
        'status': 'cancelled',
        'cancel': {'refund_amount': 6500, 'refund_date': '2026-12-10', 'kept_amount': 1500, 'reason': 'Mijoz qaytardi', 'by': 'Egasi'},
      }).toEntity();
      expect(s.isCancelled, isTrue);
      expect(s.cancel!.refundAmount, 6500);
      expect(s.cancel!.keptAmount, 1500);
      expect(s.cancel!.refundDate, DateTime(2026, 12, 10));
      expect(SaleDto.fromJson({...base, 'status': 'cancelled'}).toEntity().cancel!.refundAmount, isNull);
      expect(SaleDto.fromJson({...base, 'status': 'active'}).toEntity().isCancelled, isFalse);
    });
  });

  group('Mahalliy hisobot (server qoidasi)', () {
    test('kassa: o‘tgan oylar saqlanadi, dekabrda −6 500, jami = ushlab qolingan', () {
      ReportsSummaryData build(DateTime now) => buildReportsSummary(
        sales: const [],
        paymentsOf: (id) => id == 7 ? pays : const [],
        summaries: const {},
        overdueAmount: 0,
        overdueCount: 0,
        tab: ReportsTab.plan,
        now: now,
        cancelled: [cancelledSale],
      );
      final dec = build(DateTime(2026, 12, 15));
      expect(dec.totalAmount, 1500);
      expect(dec.thisMonthAmount, -6500);
      expect(dec.remaining, 0);
      expect(dec.overdueAmount, 0);
      expect(build(DateTime(2026, 11, 20)).thisMonthAmount, 1000);
    });

    test('foyda: ushlab qolingan bekor qilingan oyda sof foydaga, sotuv foydasiga emas', () {
      final dec = summarizeProfit(
        sales: [cancelledSale],
        cars: const {},
        expenses: const {},
        period: const ProfitPeriod.month(2026, 12),
        cancelled: [cancelledSale],
      );
      expect(dec.rows, isEmpty);
      expect(dec.cancelKept, 1500);
      expect(cancelKeptIn([cancelledSale], const ProfitPeriod.month(2026, 7)), 0);
      final bars = monthlyProfit(
        sales: const [],
        cars: const {},
        expenses: const {},
        months: const [ProfitPeriod.month(2026, 11), ProfitPeriod.month(2026, 12)],
        cancelled: [cancelledSale],
      );
      expect(bars.map((b) => b.profit), [0, 1500]);
    });
  });
}
