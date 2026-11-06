import 'package:avtosavdo/core/error/app_failure.dart';
import 'package:avtosavdo/features/cars/domain/entities/car.dart';
import 'package:avtosavdo/features/costs/domain/entities/car_expense.dart';
import 'package:avtosavdo/features/costs/domain/entities/overhead.dart';
import 'package:avtosavdo/features/costs/domain/logic/costs.dart';
import 'package:avtosavdo/features/costs/domain/repositories/costs_repositories.dart';
import 'package:avtosavdo/features/costs/domain/usecases/costs_usecases.dart';
import 'package:avtosavdo/features/sales/domain/entities/sale.dart';
import 'package:flutter_test/flutter_test.dart';

Car _car(int id, {int? total, int purchasePrice = 0, CarStatus status = CarStatus.sold}) => Car(
  id: id,
  model: 'Cobalt $id',
  price: 0,
  status: status,
  purchasePrice: purchasePrice,
  totalExpenses: total,
  createdAt: DateTime(2026, 1, 1),
);

Sale _sale(int carId, DateTime date, int price, {bool legacy = false}) => Sale(
  id: carId * 10,
  carId: carId,
  buyerName: 'Xaridor',
  type: SaleType.cash,
  saleDate: date,
  price: price,
  downPayment: price,
  isLegacy: legacy,
  createdAt: date,
);

int _ids = 0;
CarExpense _exp(int carId, String title, int amount, [DateTime? date]) =>
    CarExpense(id: '${++_ids}', carId: carId, date: date ?? DateTime(2026, 1, 5), title: title, amount: amount);

CarExpense _buy(int carId, int amount) => _exp(carId, purchaseExpenseTitle, amount);

class _MemoryExpenses implements CarExpensesRepository {
  final data = <int, List<CarExpense>>{};
  final requested = <int>[];
  var _next = 100;

  @override
  Stream<void> get changes => const Stream.empty();

  @override
  Future<List<CarExpense>> getExpenses(int carId, {bool refresh = false}) async {
    requested.add(carId);
    return List.of(data[carId] ?? const []);
  }

  @override
  Future<void> addExpense({required int carId, required DateTime date, required String title, required int amount}) async =>
      (data[carId] ??= []).add(CarExpense(id: '${_next++}', carId: carId, date: date, title: title, amount: amount));

  @override
  Future<void> deleteExpense(CarExpense expense) async => data[expense.carId]?.removeWhere((e) => e.id == expense.id);
}

void main() {
  group('Tannarx', () {
    test('olingan narx — "Mashina olingan narxi" yozuvi, qolgani xarajat', () {
      final cost = carCostOf(car: _car(1), expenses: [_buy(1, 8000), _exp(1, 'Ta’mir', 300), _exp(1, 'Hujjat rasmiylashtirish', 200)]);
      expect(cost.purchase, 8000);
      expect(cost.extra, 500);
      expect(cost.total, 8500);
      expect(cost.known, isTrue);
      expect(cost.profitAt(9500), 1000);
      expect(cost.profitAt(8000), -500);
      expect(cost.profitAt(0), isNull);
    });

    test('sarlavha katta-kichik harf va bo‘shliqlarga qaramaydi', () {
      expect(isPurchaseTitle('  mashina OLINGAN narxi '), isTrue);
      expect(isPurchaseTitle('Ta’mir'), isFalse);
    });

    test('olingan narxi yo‘q — tannarx noma’lum (foyda hisoblanmaydi)', () {
      final cost = carCostOf(car: _car(1), expenses: [_exp(1, 'Ta’mir', 300)]);
      expect(cost.known, isFalse);
      expect(cost.profitAt(9000), isNull);
    });

    test('serverdagi purchase_price — zaxira', () {
      expect(carCostOf(car: _car(1, purchasePrice: 7000), expenses: [_exp(1, 'Yuvish', 20)]).purchase, 7000);
    });

    test('ro‘yxat yuklanmagan: xarajat yozuvi yo‘q bo‘lsa aniq, bo‘lsa — noma’lum', () {
      expect(carCostOf(car: _car(1, total: 0)).loaded, isTrue);
      expect(carCostOf(car: _car(1, total: 0)).known, isFalse);
      expect(carCostOf(car: _car(1, total: 0, purchasePrice: 5000)).known, isTrue);
      expect(carCostOf(car: _car(1, total: 9000)).loaded, isFalse);
      expect(carCostOf(car: _car(1)).loaded, isFalse);
    });

    test('qachon yuklash kerak va ro‘yxat eskirgani', () {
      expect(needsExpenses(_car(1, total: 0)), isFalse);
      expect(needsExpenses(_car(1, total: 100)), isTrue);
      expect(needsExpenses(_car(1)), isTrue);
      expect(expensesStale(_car(1, total: 8300), [_buy(1, 8000), _exp(1, 'Ta’mir', 300)]), isFalse);
      expect(expensesStale(_car(1, total: 8500), [_buy(1, 8000), _exp(1, 'Ta’mir', 300)]), isTrue);
      expect(expensesStale(_car(1), [_buy(1, 8000)]), isFalse);
    });
  });

  group('Davr foydasi', () {
    final cars = {
      for (final id in [1, 2, 3, 4]) id: _car(id),
    };
    final expenses = {
      1: [_buy(1, 8000), _exp(1, 'Ta’mir', 300, DateTime(2026, 9, 20))],
      2: [_buy(2, 5000)],
      3: [_exp(3, 'Yuvish', 20)], // olingan narxi kiritilmagan
    };
    final sales = [
      _sale(1, DateTime(2026, 10, 3), 9500),
      _sale(2, DateTime(2026, 10, 25), 4800),
      _sale(3, DateTime(2026, 10, 10), 7000),
      _sale(4, DateTime(2026, 10, 12), 6000, legacy: true),
      _sale(1, DateTime(2026, 9, 1), 1), // boshqa oy
    ];
    final overheads = [
      Overhead(id: 'a', date: DateTime(2026, 10, 5), category: 'Ijara', amount: 200),
      Overhead(id: 'b', date: DateTime(2026, 9, 5), category: 'Ijara', amount: 200),
      Overhead(id: 'c', date: DateTime(2026, 10, 7), category: 'Reklama', note: 'Instagram', amount: 50),
    ];

    ProfitSummary october() =>
        summarizeProfit(sales: sales, cars: cars, expenses: expenses, overheads: overheads, period: const ProfitPeriod.month(2026, 10));

    test('olingan narxi + xarajatlar → sotilgan narxi = foyda', () {
      final s = october();
      expect(s.rows.length, 3, reason: 'avvalgi shartnoma va boshqa oy kirmaydi');
      expect(s.countedCount, 2);
      expect(s.purchase, 13000);
      expect(s.carExpenses, 300);
      expect(s.overheads, 250);
      expect(s.expenses, 550);
      expect(s.revenue, 14300);
      expect(s.carsProfit, 1000); // (9500 − 8300) + (4800 − 5000)
      expect(s.profit, 750);
      expect(s.profit, s.revenue - s.purchase - s.expenses);
    });

    test('avvalgi shartnoma va olingan narxi yo‘q mashina alohida sanaladi', () {
      final s = october();
      expect(s.legacyCount, 1);
      expect(s.missingPurchaseCount, 1);
      expect(s.pendingCount, 0);
      expect(s.rows.first.sale.saleDate, DateTime(2026, 10, 25), reason: 'yangisi birinchi');
    });

    test('mashina xarajati sotilgan oyda kiradi (xarajat sanasi boshqa oyda bo‘lsa ham)', () {
      final s = october();
      expect(s.lines.where((l) => l.carId == 1).single.amount, 300);
      final sept = summarizeProfit(
        sales: sales.where((x) => x.saleDate.month == 10).toList(),
        cars: cars,
        expenses: expenses,
        overheads: overheads,
        period: const ProfitPeriod.month(2026, 9),
      );
      expect(sept.carExpenses, 0);
      expect(sept.overheads, 200);
      expect(sept.profit, -200, reason: 'sotuvsiz oyda umumiy xarajat — zarar');
    });

    test('xarajatlar ro‘yxati: mashina xarajatlari va umumiy xarajatlar, yangisi birinchi', () {
      final lines = october().lines;
      expect(lines.map((l) => l.title), ['Reklama', 'Ijara', 'Ta’mir']);
      expect(lines.first.subtitle, 'Instagram');
      expect(lines[1].subtitle, 'Umumiy xarajat');
      expect(lines.first.overheadId, 'c');
      expect(lines.last.subtitle, 'Cobalt 1');
    });

    test('yuklanmagan xarajatlar — hisobga kirmaydi, "yuklanmoqda" deb sanaladi', () {
      final s = summarizeProfit(
        sales: [_sale(5, DateTime(2026, 10, 3), 9000)],
        cars: {5: _car(5, total: 8000)},
        expenses: const {},
        overheads: const [],
        period: const ProfitPeriod.month(2026, 10),
      );
      expect(s.pendingCount, 1);
      expect(s.countedCount, 0);
      expect(s.profit, 0);
    });

    test('yil va butun davr', () {
      final year = summarizeProfit(
        sales: sales,
        cars: cars,
        expenses: expenses,
        overheads: overheads,
        period: const ProfitPeriod.year(2026),
      );
      expect(year.overheads, 450);
      final all = summarizeProfit(sales: sales, cars: cars, expenses: expenses, overheads: overheads, period: const ProfitPeriod.all());
      expect(all.rows.length, year.rows.length);
    });

    test('oyma-oy foyda', () {
      final months = monthlyProfit(
        sales: sales,
        cars: cars,
        expenses: expenses,
        overheads: overheads,
        months: const [ProfitPeriod.month(2026, 9), ProfitPeriod.month(2026, 10)],
      );
      // Sentabr: mashina 1 (1$ ga, xarajat bilan 8300) — 8299 zarar, ijara 200.
      expect(months.map((m) => m.profit), [1 - 8300 - 200, 750]);
      expect(months.last.period, const ProfitPeriod.month(2026, 10));
    });

    test('ombordagi mashinalar xarajati — olingan narxsiz', () {
      final stock = [_car(7, status: CarStatus.stock), _car(8, status: CarStatus.stock), _car(9, status: CarStatus.stock)];
      final r = stockExpenses(
        stock: stock,
        expenses: {
          7: [_buy(7, 6000), _exp(7, 'Bo‘yoq ishlari', 400)],
          8: [_buy(8, 3000)],
        },
      );
      expect(r.amount, 400);
      expect(r.cars, 1);
    });
  });

  group('Davr', () {
    test('oy va yil almashtirish, yozuvlar', () {
      const nov = ProfitPeriod.month(2026, 11);
      expect(nov.shift(2), const ProfitPeriod.month(2027, 1));
      expect(nov.shift(-11), const ProfitPeriod.month(2025, 12));
      expect(nov.label, 'Noyabr 2026');
      expect(const ProfitPeriod.year(2026).label, '2026-yil');
      expect(const ProfitPeriod.all().label, 'Butun davr');
      expect(nov.isBefore(DateTime(2026, 11, 6)), isFalse);
      expect(nov.shift(-1).isBefore(DateTime(2026, 11, 6)), isTrue);
      expect(nov.contains(DateTime(2026, 11, 30)), isTrue);
      expect(nov.contains(DateTime(2026, 12, 1)), isFalse);
    });

    test('diagramma oylari', () {
      final now = DateTime(2026, 11, 6);
      final six = chartMonths(const ProfitPeriod.month(2026, 2), now);
      expect(six.first, const ProfitPeriod.month(2025, 9));
      expect(six.last, const ProfitPeriod.month(2026, 2));
      expect(chartMonths(const ProfitPeriod.year(2026), now).length, 11, reason: 'kelgusi oylar ko‘rsatilmaydi');
      expect(chartMonths(const ProfitPeriod.year(2025), now).length, 12);
      final all = chartMonths(const ProfitPeriod.all(), now);
      expect(all.length, 12);
      expect(all.last, const ProfitPeriod.month(2026, 11));
    });
  });

  group('Use case', () {
    test('olingan narxini almashtirish: eskisi o‘chadi, yangisi qo‘shiladi', () async {
      final repo = _MemoryExpenses();
      repo.data[1] = [_buy(1, 7000), _exp(1, 'Ta’mir', 100)];
      await SetPurchasePrice(repo)(carId: 1, amount: 7500, date: DateTime(2026, 1, 1));
      expect(repo.data[1]!.where((e) => e.isPurchase).map((e) => e.amount), [7500]);
      expect(repo.data[1]!.where((e) => !e.isPurchase).length, 1);

      await SetPurchasePrice(repo)(carId: 1, amount: 0, date: DateTime(2026, 1, 1));
      expect(repo.data[1]!.where((e) => e.isPurchase), isEmpty);
    });

    test('xarajat qo‘shish: nomi va summasi majburiy', () async {
      final repo = _MemoryExpenses();
      final add = AddCarExpense(repo);
      await expectLater(add(carId: 1, title: '  ', amount: 10, date: DateTime(2026, 1, 1)), throwsA(isA<AppFailure>()));
      await expectLater(add(carId: 1, title: 'Ta’mir', amount: 0, date: DateTime(2026, 1, 1)), throwsA(isA<AppFailure>()));
      await add(carId: 1, title: ' Ta’mir ', amount: 300, date: DateTime(2026, 1, 1));
      expect(repo.data[1]!.single.title, 'Ta’mir');
    });

    test('bir nechta mashina: xarajatsizlariga so‘rov yuborilmaydi, eskirgani qayta yuklanadi', () async {
      final repo = _MemoryExpenses();
      repo.data[1] = [_buy(1, 8000)];
      repo.data[2] = [_buy(2, 5000), _exp(2, 'Yuvish', 20)];
      final load = LoadCarsExpenses(repo);
      final cars = [_car(1, total: 8000), _car(2, total: 5020), _car(3, total: 0), _car(4)];
      final first = await load(cars);
      expect(repo.requested..sort(), [1, 2, 4]);
      expect(first.keys.toSet(), {1, 2, 4});

      repo.requested.clear();
      final again = await load([_car(1, total: 8000), _car(2, total: 5500)], known: first);
      expect(repo.requested, [2], reason: 'faqat jami summasi o‘zgargani');
      expect(again.keys, [2]);
    });
  });
}
