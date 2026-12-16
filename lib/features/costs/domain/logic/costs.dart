// Tannarx, xarajatlar va foyda hisobi (saytdagi `src/lib/costs.ts` bilan bir xil qoidalar).
//
// Mashina olingan narxi serverda mashinaning xarajati sifatida saqlanadi (sarlavha: [purchaseExpenseTitle]),
// qolgan xarajatlar (ta'mir, bo'yoq, hujjat...) — oddiy xarajat.
//   Tannarx = olingan narx + xarajatlar.
//   Foyda   = sotilgan narx − olingan narx − mashina xarajatlari.
//   Davr foydasi va sof foyda — faqat serverda (`GET /reports/profit`, BL-01; `profit_ranges.dart`).
// Xarajat faqat mashinaga qo'shiladi (mashina sahifasida) va o'sha mashina sotilgan oyda hisobga kiradi.
// Avvalgi (tarixdan kiritilgan) shartnomalar va olingan narxi kiritilmagan mashinalar foydaga qo'shilmaydi.
import 'package:equatable/equatable.dart';

import '../../../../core/utils/format.dart' show monthName;
import '../../../cars/domain/entities/car.dart';
import '../../../sales/domain/entities/sale.dart';
import '../entities/car_expense.dart';

const purchaseExpenseTitle = 'Mashina olingan narxi';

bool isPurchaseTitle(String title) => title.trim().toLowerCase() == purchaseExpenseTitle.toLowerCase();

/// Mashina xarajatlari uchun tez tanlanadigan nomlar.
const expensePresets = [
  'Ta‘mir',
  'Ehtiyot qism',
  'Bo‘yoq ishlari',
  'Polirovka va tonirovka',
  'Hujjat rasmiylashtirish',
  'Vositachi haqi',
  'Transport',
  'Yoqilg‘i',
  'Yuvish',
];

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

/// Serverdagi xulosa bo'yicha: foyda hisobi uchun mashina xarajatlarini yuklash kerakmi.
/// v3 server tannarxni o'zi beradi ([Car.costTotal]) — so'rov kerak emas. Eski serverda xarajat yozuvi
/// umuman yo'q bo'lsa ([Car.totalExpenses] == 0) ham so'rov yuborilmaydi.
bool needsExpenses(Car car) => car.costTotal == null && (car.totalExpenses == null || car.totalExpenses! > 0);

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
  // Ro'yxat yuklanmagan: v3 server tannarxni beradi — `cost_total` (olingan narx + xarajatlar).
  // `purchase_price + total_expenses` QILINMAYDI: `total_expenses` olingan narxni o'z ichiga oladi.
  if (car != null && car.costTotal != null) {
    final total = car.costTotal!;
    final purchase = car.purchasePrice.clamp(0, total);
    return CarCost(purchase: purchase, extra: total - purchase, loaded: true);
  }
  // Eski server: xarajat yozuvi yo'qligi aniq — faqat serverdagi olingan narx.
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

/// Davrda sotilgan (bekor qilinmagan, avvalgi emas) mashinalar — har birining tannarxi va foydasi, yangisi birinchi.
/// Faqat RO'YXAT uchun (mashina sahifasidagi kabi). Davr jami (foyda, sof foyda, umumiy xarajat) — serverdan
/// (`GET /reports/profit`, BL-01): ilova davr yig'indisini o'zi hisoblamaydi.
List<SaleProfit> soldInPeriod({
  required List<Sale> sales,
  required Map<int, Car> cars,
  required Map<int, List<CarExpense>> expenses,
  required ProfitPeriod period,
}) => [
  for (final s in sales)
    if (period.contains(s.saleDate) && !s.isCancelled && !s.isLegacy)
      SaleProfit(
        sale: s,
        car: cars[s.carId],
        cost: carCostOf(car: cars[s.carId], expenses: expenses[s.carId]),
      ),
]..sort((a, b) => b.sale.saleDate.compareTo(a.sale.saleDate));

/// Diagramma ustuni: bir oy summasi (foyda yoki tushum — serverdan).
class MonthProfit extends Equatable {
  const MonthProfit({required this.year, required this.month, required this.profit});

  final int year;
  final int month;

  /// Ustun summasi: sof foyda (manfiy — zarar) yoki tushum.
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
