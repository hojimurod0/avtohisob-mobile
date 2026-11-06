// Tannarx, xarajatlar va foyda hisobi (saytdagi `src/lib/costs.ts` bilan bir xil qoidalar).
//
// Mashina olingan narxi serverda mashinaning xarajati sifatida saqlanadi (sarlavha: [purchaseExpenseTitle]),
// qolgan xarajatlar (ta'mir, bo'yoq, hujjat...) — oddiy xarajat.
//   Tannarx = olingan narx + xarajatlar.
//   Foyda   = sotilgan narx − olingan narx − mashina xarajatlari.
//   Davr foydasi = shu davrda sotilgan mashinalar foydasi − shu davrdagi umumiy xarajatlar.
// Mashina xarajatlari o'sha mashina sotilgan oyda hisobga kiradi, umumiy xarajatlar — to'langan oyida.
// Avvalgi (tarixdan kiritilgan) shartnomalar va olingan narxi kiritilmagan mashinalar foydaga qo'shilmaydi.
import 'package:equatable/equatable.dart';

import '../../../../core/utils/format.dart' show monthName;
import '../../../cars/domain/entities/car.dart';
import '../../../sales/domain/entities/sale.dart';
import '../entities/car_expense.dart';
import '../entities/overhead.dart';

const purchaseExpenseTitle = 'Mashina olingan narxi';

bool isPurchaseTitle(String title) => title.trim().toLowerCase() == purchaseExpenseTitle.toLowerCase();

/// Mashina xarajatlari uchun tez tanlanadigan nomlar.
const expensePresets = [
  'Ta’mir',
  'Ehtiyot qism',
  'Bo‘yoq ishlari',
  'Polirovka va tonirovka',
  'Hujjat rasmiylashtirish',
  'Vositachi haqi',
  'Transport',
  'Yoqilg‘i',
  'Yuvish',
];

/// Umumiy (biznes) xarajat turlari.
const overheadCategories = ['Ijara', 'Xodimlar oyligi', 'Reklama', 'Kommunal to‘lovlar', 'Soliq', 'Aloqa va internet', 'Boshqa'];

int _sum(Iterable<int> values) => values.fold(0, (a, v) => a + v);

/// Bitta mashina tannarxi.
class CarCost extends Equatable {
  const CarCost({this.purchase = 0, this.extra = 0, this.loaded = false});

  /// Mashina olingan narxi.
  final int purchase;

  /// Qo'shimcha xarajatlar (ta'mir, hujjat va h.k.).
  final int extra;

  /// Xarajatlar ro'yxati ma'lum (serverdan yuklangan yoki xarajat yo'qligi aniq).
  final bool loaded;

  static const unknown = CarCost();

  int get total => purchase + extra;

  /// Olingan narxi kiritilgan — foyda hisoblanadi.
  bool get known => loaded && purchase > 0;

  /// Shu narxda sotilsa foyda (manfiy — zarar). Tannarx yoki narx noma'lum bo'lsa null.
  int? profitAt(int price) => known && price > 0 ? price - total : null;

  @override
  List<Object?> get props => [purchase, extra, loaded];
}

/// Serverdagi xulosa ([Car.totalExpenses]) bo'yicha: mashina xarajatlarini yuklash kerakmi.
/// Xarajat yozuvi umuman yo'q bo'lsa (0) — so'rov yuborilmaydi.
bool needsExpenses(Car car) => car.totalExpenses == null || car.totalExpenses! > 0;

/// Yuklangan ro'yxat eskirgan: serverdagi jami summa boshqacha (masalan, saytda xarajat qo'shilgan).
bool expensesStale(Car car, List<CarExpense> expenses) =>
    car.totalExpenses != null && car.totalExpenses != _sum(expenses.map((e) => e.amount));

/// Mashina tannarxi. [expenses] — serverdan yuklangan ro'yxat (null — hali yuklanmagan).
CarCost carCostOf({Car? car, List<CarExpense>? expenses}) {
  if (expenses != null) {
    final bought = _sum(expenses.where((e) => e.isPurchase).map((e) => e.amount));
    final extra = _sum(expenses.where((e) => !e.isPurchase).map((e) => e.amount));
    return CarCost(purchase: bought > 0 ? bought : (car?.purchasePrice ?? 0), extra: extra, loaded: true);
  }
  // Ro'yxat yuklanmagan, lekin xarajat yozuvi yo'qligi aniq — faqat serverdagi olingan narx.
  if (car != null && car.totalExpenses == 0) return CarCost(purchase: car.purchasePrice, loaded: true);
  return CarCost.unknown;
}

/// Sotuv bo'yicha foyda.
class SaleProfit extends Equatable {
  const SaleProfit({required this.sale, this.car, required this.cost});

  final Sale sale;
  final Car? car;
  final CarCost cost;

  int get revenue => sale.price;

  /// null — olingan narxi kiritilmagan (yoki hali yuklanmagan), foyda hisoblanmaydi.
  int? get profit => cost.known ? sale.price - cost.total : null;

  @override
  List<Object?> get props => [sale, car, cost];
}

/// Hisobot davri.
enum ProfitMode { month, year, all }

class ProfitPeriod extends Equatable {
  const ProfitPeriod._(this.mode, this.year, this.month);

  const ProfitPeriod.month(int year, int month) : this._(ProfitMode.month, year, month);

  const ProfitPeriod.year(int year) : this._(ProfitMode.year, year, 1);

  const ProfitPeriod.all() : this._(ProfitMode.all, 0, 1);

  /// Berilgan sanani o'z ichiga olgan oy.
  factory ProfitPeriod.monthOf(DateTime d) => ProfitPeriod.month(d.year, d.month);

  final ProfitMode mode;
  final int year;
  final int month;

  bool contains(DateTime d) => switch (mode) {
    ProfitMode.all => true,
    ProfitMode.year => d.year == year,
    ProfitMode.month => d.year == year && d.month == month,
  };

  /// Oldingi / keyingi oy yoki yil ("Hammasi" o'zgarmaydi).
  ProfitPeriod shift(int n) => switch (mode) {
    ProfitMode.all => this,
    ProfitMode.year => ProfitPeriod.year(year + n),
    ProfitMode.month => ProfitPeriod.monthOf(DateTime(year, month + n)),
  };

  /// Kelajakdagi davr emas (keyingisiga o'tish mumkinmi).
  bool isBefore(DateTime now) => switch (mode) {
    ProfitMode.all => false,
    ProfitMode.year => year < now.year,
    ProfitMode.month => year < now.year || (year == now.year && month < now.month),
  };

  /// "Noyabr 2026", "2026-yil", "Butun davr".
  String get label => switch (mode) {
    ProfitMode.all => 'Butun davr',
    ProfitMode.year => '$year-yil',
    ProfitMode.month => '${monthName(DateTime(year, month))} $year',
  };

  @override
  List<Object?> get props => [mode, year, month];
}

/// Xarajatlar ro'yxati qatori: mashina xarajati yoki umumiy xarajat.
class ExpenseLine extends Equatable {
  const ExpenseLine({
    required this.id,
    required this.date,
    required this.title,
    required this.subtitle,
    required this.amount,
    this.carId,
    this.overheadId,
  });

  final String id;
  final DateTime date;
  final String title;
  final String subtitle;
  final int amount;

  /// Mashina xarajati bo'lsa — mashina.
  final int? carId;

  /// Umumiy xarajat bo'lsa — uning identifikatori (o'chirish uchun).
  final String? overheadId;

  @override
  List<Object?> get props => [id, date, title, subtitle, amount, carId, overheadId];
}

/// Davr bo'yicha foyda hisoboti.
class ProfitSummary extends Equatable {
  const ProfitSummary({required this.rows, this.legacyCount = 0, this.overheads = 0, this.lines = const []});

  /// Shu davrda sotilgan (avvalgi emas) mashinalar, yangisi birinchi.
  final List<SaleProfit> rows;

  /// Avvalgi (tarixdan kiritilgan) shartnomalar — foydaga qo'shilmaydi.
  final int legacyCount;

  /// Shu davrdagi umumiy xarajatlar.
  final int overheads;

  /// Mashina xarajatlari (sotilganlar) va umumiy xarajatlar, yangisi birinchi.
  final List<ExpenseLine> lines;

  Iterable<SaleProfit> get _counted => rows.where((r) => r.cost.known);

  /// Foyda hisoblangan mashinalar soni.
  int get countedCount => _counted.length;

  /// Olingan narxi kiritilmagan sotuvlar.
  int get missingPurchaseCount => rows.where((r) => r.cost.loaded && !r.cost.known).length;

  /// Xarajatlari hali yuklanmagan sotuvlar.
  int get pendingCount => rows.where((r) => !r.cost.loaded).length;

  int get purchase => _sum(_counted.map((r) => r.cost.purchase));

  int get carExpenses => _sum(_counted.map((r) => r.cost.extra));

  /// Hisoblangan mashinalar sotilgan narxi.
  int get revenue => _sum(_counted.map((r) => r.revenue));

  /// Mashinalar bo'yicha foyda (umumiy xarajatlarsiz).
  int get carsProfit => _sum(_counted.map((r) => r.profit!));

  /// Qilingan xarajatlar: mashinalarga + umumiy.
  int get expenses => carExpenses + overheads;

  /// Yakuniy foyda (manfiy — zarar).
  int get profit => carsProfit - overheads;

  @override
  List<Object?> get props => [rows, legacyCount, overheads, lines];
}

/// Davr hisoboti. [expenses] — mashina bo'yicha yuklangan xarajatlar (yo'q — hali yuklanmagan).
ProfitSummary summarizeProfit({
  required List<Sale> sales,
  required Map<int, Car> cars,
  required Map<int, List<CarExpense>> expenses,
  required List<Overhead> overheads,
  required ProfitPeriod period,
}) {
  final inPeriod = sales.where((s) => period.contains(s.saleDate)).toList();
  final rows = [
    for (final s in inPeriod)
      if (!s.isLegacy)
        SaleProfit(
          sale: s,
          car: cars[s.carId],
          cost: carCostOf(car: cars[s.carId], expenses: expenses[s.carId]),
        ),
  ]..sort((a, b) => b.sale.saleDate.compareTo(a.sale.saleDate));

  final lines = <ExpenseLine>[];
  for (final r in rows) {
    if (!r.cost.known) continue;
    for (final e in expenses[r.sale.carId] ?? const <CarExpense>[]) {
      if (e.isPurchase) continue;
      lines.add(
        ExpenseLine(
          id: 'e${e.id}',
          date: e.date,
          title: e.title,
          subtitle: r.car?.model ?? 'Mashina',
          amount: e.amount,
          carId: r.sale.carId,
        ),
      );
    }
  }
  final periodOverheads = overheads.where((o) => period.contains(o.date)).toList();
  for (final o in periodOverheads) {
    lines.add(
      ExpenseLine(
        id: 'o${o.id}',
        date: o.date,
        title: o.category,
        subtitle: o.note.isEmpty ? 'Umumiy xarajat' : o.note,
        amount: o.amount,
        overheadId: o.id,
      ),
    );
  }
  lines.sort((a, b) => b.date.compareTo(a.date));

  return ProfitSummary(
    rows: rows,
    legacyCount: inPeriod.length - rows.length,
    overheads: _sum(periodOverheads.map((o) => o.amount)),
    lines: lines,
  );
}

/// Diagramma ustuni: bir oy foydasi.
class MonthProfit extends Equatable {
  const MonthProfit({required this.year, required this.month, required this.profit});

  final int year;
  final int month;

  /// Yakuniy foyda (manfiy — zarar).
  final int profit;

  ProfitPeriod get period => ProfitPeriod.month(year, month);

  @override
  List<Object?> get props => [year, month, profit];
}

/// Diagrammadagi oylar: oy rejimida — tanlangan oygacha 6 oy, yil rejimida — o'sha yilning bugungacha bo'lgan oylari,
/// hammasida — oxirgi 12 oy.
List<ProfitPeriod> chartMonths(ProfitPeriod period, DateTime now) => switch (period.mode) {
  ProfitMode.month => [for (var i = 5; i >= 0; i--) period.shift(-i)],
  ProfitMode.year => [
    for (var m = 1; m <= 12; m++)
      if (period.year < now.year || (period.year == now.year && m <= now.month)) ProfitPeriod.month(period.year, m),
  ],
  ProfitMode.all => [for (var i = 11; i >= 0; i--) ProfitPeriod.monthOf(DateTime(now.year, now.month - i))],
};

/// Oyma-oy foyda.
List<MonthProfit> monthlyProfit({
  required List<Sale> sales,
  required Map<int, Car> cars,
  required Map<int, List<CarExpense>> expenses,
  required List<Overhead> overheads,
  required List<ProfitPeriod> months,
}) => [
  for (final m in months)
    MonthProfit(
      year: m.year,
      month: m.month,
      profit: summarizeProfit(sales: sales, cars: cars, expenses: expenses, overheads: overheads, period: m).profit,
    ),
];

/// Omborda turgan (hali sotilmagan) mashinalarga qilingan xarajatlar — sotilgach foydaga qo'shiladi.
({int amount, int cars}) stockExpenses({required Iterable<Car> stock, required Map<int, List<CarExpense>> expenses}) {
  var amount = 0;
  var count = 0;
  for (final car in stock) {
    final extra = carCostOf(car: car, expenses: expenses[car.id]).extra;
    if (extra > 0) {
      amount += extra;
      count++;
    }
  }
  return (amount: amount, cars: count);
}
