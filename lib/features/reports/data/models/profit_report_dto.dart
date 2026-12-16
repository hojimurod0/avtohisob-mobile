import 'package:json_annotation/json_annotation.dart';

import '../../../../core/network/json_parsers.dart';
import '../../domain/entities/profit_report.dart';

part 'profit_report_dto.g.dart';

/// Summa yoki son: raqam yoki raqamli satr (yaxlitlanadi); boshqasi — 0.
int _n(Object? v) => v is num ? v.round() : num.tryParse('${v ?? ''}'.trim())?.round() ?? 0;

/// Foyda ko'rsatkichlari javobda alohida obyekt emas, yuqori darajadagi maydonlar — butun obyekt o'qiladi.
Object? _self(Map<dynamic, dynamic> json, String _) => json;

Map<String, dynamic> _map(Object? v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

/// `GET /reports/profit` va `by_month[]` dagi foyda ko'rsatkichlari.
@JsonSerializable(fieldRename: FieldRename.snake, createToJson: false)
class ProfitFiguresDto {
  const ProfitFiguresDto({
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

  @JsonKey(fromJson: _n)
  final int salesCount;
  @JsonKey(fromJson: _n)
  final int knownCount;
  @JsonKey(fromJson: _n)
  final int unknownCount;
  @JsonKey(fromJson: _n)
  final int revenue;
  @JsonKey(fromJson: _n)
  final int knownRevenue;
  @JsonKey(fromJson: _n)
  final int purchase;
  @JsonKey(fromJson: _n)
  final int carExpenses;
  @JsonKey(fromJson: _n)
  final int cost;
  @JsonKey(fromJson: _n)
  final int grossProfit;
  @JsonKey(fromJson: _n)
  final int overheads;
  @JsonKey(fromJson: _n)
  final int overheadsCount;
  @JsonKey(fromJson: _n)
  final int expensesTotal;
  @JsonKey(fromJson: _n)
  final int cancelKept;
  @JsonKey(fromJson: _n)
  final int cancelCount;
  @JsonKey(fromJson: _n)
  final int netProfit;

  factory ProfitFiguresDto.fromJson(Map<String, dynamic> json) => _$ProfitFiguresDtoFromJson(json);

  static ProfitFiguresDto _fromAny(Object? v) => ProfitFiguresDto.fromJson(_map(v));

  ProfitFigures toEntity() => ProfitFigures(
    salesCount: salesCount,
    knownCount: knownCount,
    unknownCount: unknownCount,
    revenue: revenue,
    knownRevenue: knownRevenue,
    purchase: purchase,
    carExpenses: carExpenses,
    cost: cost,
    grossProfit: grossProfit,
    overheads: overheads,
    overheadsCount: overheadsCount,
    expensesTotal: expensesTotal,
    cancelKept: cancelKept,
    cancelCount: cancelCount,
    netProfit: netProfit,
  );
}

/// `by_month[]`: oy (`YYYY-MM`), foyda ko'rsatkichlari va kassa tushumi.
@JsonSerializable(fieldRename: FieldRename.snake, createToJson: false)
class ProfitMonthDto {
  const ProfitMonthDto({required this.month, required this.figures, this.cashReceived = 0, this.planReceived = 0, this.refunded = 0});

  @JsonKey(fromJson: strFrom)
  final String month;
  @JsonKey(readValue: _self, fromJson: ProfitFiguresDto._fromAny)
  final ProfitFiguresDto figures;
  @JsonKey(fromJson: _n)
  final int cashReceived;
  @JsonKey(fromJson: _n)
  final int planReceived;
  @JsonKey(fromJson: _n)
  final int refunded;

  factory ProfitMonthDto.fromJson(Map<String, dynamic> json) => _$ProfitMonthDtoFromJson(json);

  static ProfitMonthDto _fromAny(Object? v) => ProfitMonthDto.fromJson(_map(v));

  /// Oy kaliti noto'g'ri bo'lsa — null (qator tashlab yuboriladi).
  ProfitMonth? toEntity() {
    final parts = month.trim().split('-');
    final y = parts.length >= 2 ? int.tryParse(parts[0]) : null;
    final m = parts.length >= 2 ? int.tryParse(parts[1]) : null;
    if (y == null || m == null || m < 1 || m > 12) return null;
    return ProfitMonth(
      year: y,
      month: m,
      figures: figures.toEntity(),
      cashReceived: cashReceived,
      planReceived: planReceived,
      refunded: refunded,
    );
  }
}

@JsonSerializable(fieldRename: FieldRename.snake, createToJson: false)
class ProfitCashBucketDto {
  const ProfitCashBucketDto({this.received = 0, this.refunded = 0, this.paymentsCount = 0, this.soldCount = 0});

  @JsonKey(fromJson: _n)
  final int received;
  @JsonKey(fromJson: _n)
  final int refunded;
  @JsonKey(fromJson: _n)
  final int paymentsCount;
  @JsonKey(fromJson: _n)
  final int soldCount;

  factory ProfitCashBucketDto.fromJson(Map<String, dynamic> json) => _$ProfitCashBucketDtoFromJson(json);

  static ProfitCashBucketDto _fromAny(Object? v) => ProfitCashBucketDto.fromJson(_map(v));

  ProfitCashBucket toEntity() =>
      ProfitCashBucket(received: received, refunded: refunded, paymentsCount: paymentsCount, soldCount: soldCount);
}

@JsonSerializable(fieldRename: FieldRename.snake, createToJson: false)
class ProfitCashDto {
  const ProfitCashDto({
    this.received = 0,
    this.paymentsCount = 0,
    this.refunded = 0,
    this.refundsCount = 0,
    this.cashSales = const ProfitCashBucketDto(),
    this.planSales = const ProfitCashBucketDto(),
  });

  @JsonKey(fromJson: _n)
  final int received;
  @JsonKey(fromJson: _n)
  final int paymentsCount;
  @JsonKey(fromJson: _n)
  final int refunded;
  @JsonKey(fromJson: _n)
  final int refundsCount;
  @JsonKey(fromJson: ProfitCashBucketDto._fromAny)
  final ProfitCashBucketDto cashSales;
  @JsonKey(fromJson: ProfitCashBucketDto._fromAny)
  final ProfitCashBucketDto planSales;

  factory ProfitCashDto.fromJson(Map<String, dynamic> json) => _$ProfitCashDtoFromJson(json);

  static ProfitCashDto _fromAny(Object? v) => ProfitCashDto.fromJson(_map(v));

  ProfitCash toEntity() => ProfitCash(
    received: received,
    paymentsCount: paymentsCount,
    refunded: refunded,
    refundsCount: refundsCount,
    cashSales: cashSales.toEntity(),
    planSales: planSales.toEntity(),
  );
}

@JsonSerializable(fieldRename: FieldRename.snake, createToJson: false)
class ProfitStockExpensesDto {
  const ProfitStockExpensesDto({this.amount = 0, this.carsCount = 0});

  @JsonKey(fromJson: _n)
  final int amount;
  @JsonKey(fromJson: _n)
  final int carsCount;

  factory ProfitStockExpensesDto.fromJson(Map<String, dynamic> json) => _$ProfitStockExpensesDtoFromJson(json);

  static ProfitStockExpensesDto _fromAny(Object? v) => ProfitStockExpensesDto.fromJson(_map(v));
}

List<ProfitMonthDto> _months(Object? v) =>
    v is List ? v.whereType<Map<dynamic, dynamic>>().map(ProfitMonthDto._fromAny).toList() : const [];

/// `GET /reports/profit?from=&to=` javobi (backend `ProfitReportResponseDto`).
@JsonSerializable(fieldRename: FieldRename.snake, createToJson: false)
class ProfitReportDto {
  const ProfitReportDto({
    this.from,
    this.to,
    this.currency = 'USD',
    required this.totals,
    this.legacyCount = 0,
    this.cash = const ProfitCashDto(),
    this.stockExpenses = const ProfitStockExpensesDto(),
    this.byMonth = const [],
  });

  @JsonKey(fromJson: dateOrNull)
  final DateTime? from;
  @JsonKey(fromJson: dateOrNull)
  final DateTime? to;
  @JsonKey(fromJson: _currency)
  final String currency;
  @JsonKey(readValue: _self, fromJson: ProfitFiguresDto._fromAny)
  final ProfitFiguresDto totals;
  @JsonKey(fromJson: _n)
  final int legacyCount;
  @JsonKey(fromJson: ProfitCashDto._fromAny)
  final ProfitCashDto cash;
  @JsonKey(fromJson: ProfitStockExpensesDto._fromAny)
  final ProfitStockExpensesDto stockExpenses;
  @JsonKey(fromJson: _months)
  final List<ProfitMonthDto> byMonth;

  factory ProfitReportDto.fromJson(Map<String, dynamic> json) => _$ProfitReportDtoFromJson(json);

  static String _currency(Object? v) => strFrom(v).isEmpty ? 'USD' : strFrom(v);

  ProfitReport toEntity() => ProfitReport(
    from: from,
    to: to,
    currency: currency,
    totals: totals.toEntity(),
    legacyCount: legacyCount,
    cash: cash.toEntity(),
    stockExpenses: stockExpenses.amount,
    stockCarsCount: stockExpenses.carsCount,
    byMonth: [for (final m in byMonth) ?m.toEntity()]..sort((a, b) => a.key.compareTo(b.key)),
  );
}
