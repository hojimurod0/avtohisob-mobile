// BL-01: davr bo'yicha foyda, sof foyda va kassa — faqat serverda hisoblanadi (`GET /reports/profit`, faqat egasi).
// Ilova bu raqamlarni qayta hisoblamaydi: veb va telefon bir xil javobni ko'rsatadi.
import 'package:equatable/equatable.dart';

/// Bir davr yoki bir oy foyda ko'rsatkichlari (backend `ProfitFigures`).
class ProfitFigures extends Equatable {
  const ProfitFigures({
    this.salesCount = 0,
    this.knownCount = 0,
    this.unknownCount = 0,
    this.revenue = 0,
    this.knownRevenue = 0,
    this.purchase = 0,
    this.carExpenses = 0,
    this.cost = 0,
    this.grossProfit = 0,
    this.overheads = 0,
    this.overheadsCount = 0,
    this.expensesTotal = 0,
    this.cancelKept = 0,
    this.cancelCount = 0,
    this.netProfit = 0,
  });

  static const zero = ProfitFigures();

  /// Sotilgan (bekor qilinmagan, avvalgi emas) mashinalar soni.
  final int salesCount;

  /// Tannarxi ma'lum (foydasi hisoblangan) sotuvlar.
  final int knownCount;

  /// Olingan narxi kiritilmagan sotuvlar — foydaga kirmaydi.
  final int unknownCount;

  /// Barcha sanalgan sotuvlar narxi (tannarxi noma'lumlari bilan).
  final int revenue;

  /// Tannarxi ma'lum sotuvlar narxi ("Sotilgan narxi").
  final int knownRevenue;

  /// Olingan narx.
  final int purchase;

  /// Sotilgan mashinalarga qilingan boshqa xarajatlar.
  final int carExpenses;

  /// Tannarx = purchase + carExpenses.
  final int cost;

  /// Sotuv foydasi = knownRevenue − cost.
  final int grossProfit;

  /// Umumiy (biznes) xarajatlar.
  final int overheads;
  final int overheadsCount;

  /// Jami xarajatlar = carExpenses + overheads.
  final int expensesTotal;

  /// M-1: bekor qilingan sotuvlardan ushlab qolingan pul (bekor qilingan kuni).
  final int cancelKept;
  final int cancelCount;

  /// Sof foyda = grossProfit − overheads + cancelKept (manfiy — zarar).
  final int netProfit;

  @override
  List<Object?> get props => [
    salesCount,
    knownCount,
    unknownCount,
    revenue,
    knownRevenue,
    purchase,
    carExpenses,
    cost,
    grossProfit,
    overheads,
    overheadsCount,
    expensesTotal,
    cancelKept,
    cancelCount,
    netProfit,
  ];
}

/// Bir oy: foyda ko'rsatkichlari va kassa tushumi.
class ProfitMonth extends Equatable {
  const ProfitMonth({
    required this.year,
    required this.month,
    this.figures = ProfitFigures.zero,
    this.cashReceived = 0,
    this.planReceived = 0,
    this.refunded = 0,
  });

  final int year;

  /// 1..12.
  final int month;
  final ProfitFigures figures;

  /// Naqdga o'xshash sotuvlardan sof tushum (qaytarilgani ayrilgan).
  final int cashReceived;

  /// Nasiya sotuvlardan sof tushum (qaytarilgani ayrilgan).
  final int planReceived;

  /// Mijozlarga qaytarilgan.
  final int refunded;

  /// Jami sof tushum (naqd + nasiya).
  int get received => cashReceived + planReceived;

  /// `YYYY-MM`.
  String get key => monthKey(year, month);

  @override
  List<Object?> get props => [year, month, figures, cashReceived, planReceived, refunded];
}

String monthKey(int year, int month) => '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}';

/// Kassa bo'limi: naqdga o'xshash yoki nasiya sotuvlar.
class ProfitCashBucket extends Equatable {
  const ProfitCashBucket({this.received = 0, this.refunded = 0, this.paymentsCount = 0, this.soldCount = 0});

  /// Sof kassa: to'lovlar − mijozga qaytarilgan.
  final int received;
  final int refunded;
  final int paymentsCount;

  /// Davrda sotilganlar soni (avvalgilar bilan).
  final int soldCount;

  @override
  List<Object?> get props => [received, refunded, paymentsCount, soldCount];
}

class ProfitCash extends Equatable {
  const ProfitCash({
    this.received = 0,
    this.paymentsCount = 0,
    this.refunded = 0,
    this.refundsCount = 0,
    this.cashSales = const ProfitCashBucket(),
    this.planSales = const ProfitCashBucket(),
  });

  /// Sof kassa (to'lovlar − qaytarilgan).
  final int received;
  final int paymentsCount;
  final int refunded;
  final int refundsCount;
  final ProfitCashBucket cashSales;
  final ProfitCashBucket planSales;

  @override
  List<Object?> get props => [received, paymentsCount, refunded, refundsCount, cashSales, planSales];
}

/// `GET /reports/profit` javobi.
class ProfitReport extends Equatable {
  const ProfitReport({
    this.from,
    this.to,
    this.currency = 'USD',
    this.totals = ProfitFigures.zero,
    this.legacyCount = 0,
    this.cash = const ProfitCash(),
    this.stockExpenses = 0,
    this.stockCarsCount = 0,
    this.byMonth = const [],
  });

  /// Davr chegaralari (null — chegarasiz).
  final DateTime? from;
  final DateTime? to;
  final String currency;

  /// Butun davr jami.
  final ProfitFigures totals;

  /// Davrdagi avvalgi (legacy) sotuvlar — foydaga kirmaydi.
  final int legacyCount;
  final ProfitCash cash;

  /// Omborda turgan mashinalar xarajatlari (olingan narxsiz; davrga bog'liq emas).
  final int stockExpenses;
  final int stockCarsCount;

  /// Faoliyat bo'lgan oylar (o'sish tartibida; bo'sh oylar yo'q — [monthOf] nol bilan to'ldiradi).
  final List<ProfitMonth> byMonth;

  /// Bitta oy; faoliyat bo'lmagan oy — nollar.
  ProfitMonth monthOf(int year, int month) {
    for (final m in byMonth) {
      if (m.year == year && m.month == month) return m;
    }
    return ProfitMonth(year: year, month: month);
  }

  @override
  List<Object?> get props => [from, to, currency, totals, legacyCount, cash, stockExpenses, stockCarsCount, byMonth];
}

/// So'raladigan davr: `from ≤ sana ≤ to` (null — chegarasiz).
class ReportRange extends Equatable {
  const ReportRange({this.from, this.to});

  /// Butun davr.
  const ReportRange.all() : this();

  factory ReportRange.day(DateTime d) => ReportRange(from: DateTime(d.year, d.month, d.day), to: DateTime(d.year, d.month, d.day));

  factory ReportRange.month(int year, int month) => ReportRange(from: DateTime(year, month), to: DateTime(year, month + 1, 0));

  factory ReportRange.year(int year) => ReportRange(from: DateTime(year), to: DateTime(year, 12, 31));

  final DateTime? from;
  final DateTime? to;

  @override
  List<Object?> get props => [from, to];
}

/// Repozitoriy javobi: hisobot va u qayerdan.
class ProfitReportSnapshot extends Equatable {
  const ProfitReportSnapshot(this.report, {this.savedAt});

  final ProfitReport report;

  /// Internet yo'q: oxirgi server javobi telefondagi nusxadan — saqlangan vaqti. Serverdan yangi kelgan bo'lsa null.
  final DateTime? savedAt;

  bool get isOffline => savedAt != null;

  @override
  List<Object?> get props => [report, savedAt];
}
