// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'profit_report_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ProfitFiguresDto _$ProfitFiguresDtoFromJson(Map<String, dynamic> json) => ProfitFiguresDto(
  salesCount: json['sales_count'] == null ? 0 : _n(json['sales_count']),
  knownCount: json['known_count'] == null ? 0 : _n(json['known_count']),
  unknownCount: json['unknown_count'] == null ? 0 : _n(json['unknown_count']),
  revenue: json['revenue'] == null ? 0 : _n(json['revenue']),
  knownRevenue: json['known_revenue'] == null ? 0 : _n(json['known_revenue']),
  purchase: json['purchase'] == null ? 0 : _n(json['purchase']),
  carExpenses: json['car_expenses'] == null ? 0 : _n(json['car_expenses']),
  cost: json['cost'] == null ? 0 : _n(json['cost']),
  grossProfit: json['gross_profit'] == null ? 0 : _n(json['gross_profit']),
  overheads: json['overheads'] == null ? 0 : _n(json['overheads']),
  overheadsCount: json['overheads_count'] == null ? 0 : _n(json['overheads_count']),
  expensesTotal: json['expenses_total'] == null ? 0 : _n(json['expenses_total']),
  cancelKept: json['cancel_kept'] == null ? 0 : _n(json['cancel_kept']),
  cancelCount: json['cancel_count'] == null ? 0 : _n(json['cancel_count']),
  netProfit: json['net_profit'] == null ? 0 : _n(json['net_profit']),
);

ProfitMonthDto _$ProfitMonthDtoFromJson(Map<String, dynamic> json) => ProfitMonthDto(
  month: strFrom(json['month']),
  figures: ProfitFiguresDto._fromAny(_self(json, 'figures')),
  cashReceived: json['cash_received'] == null ? 0 : _n(json['cash_received']),
  planReceived: json['plan_received'] == null ? 0 : _n(json['plan_received']),
  refunded: json['refunded'] == null ? 0 : _n(json['refunded']),
);

ProfitCashBucketDto _$ProfitCashBucketDtoFromJson(Map<String, dynamic> json) => ProfitCashBucketDto(
  received: json['received'] == null ? 0 : _n(json['received']),
  refunded: json['refunded'] == null ? 0 : _n(json['refunded']),
  paymentsCount: json['payments_count'] == null ? 0 : _n(json['payments_count']),
  soldCount: json['sold_count'] == null ? 0 : _n(json['sold_count']),
);

ProfitCashDto _$ProfitCashDtoFromJson(Map<String, dynamic> json) => ProfitCashDto(
  received: json['received'] == null ? 0 : _n(json['received']),
  paymentsCount: json['payments_count'] == null ? 0 : _n(json['payments_count']),
  refunded: json['refunded'] == null ? 0 : _n(json['refunded']),
  refundsCount: json['refunds_count'] == null ? 0 : _n(json['refunds_count']),
  cashSales: json['cash_sales'] == null ? const ProfitCashBucketDto() : ProfitCashBucketDto._fromAny(json['cash_sales']),
  planSales: json['plan_sales'] == null ? const ProfitCashBucketDto() : ProfitCashBucketDto._fromAny(json['plan_sales']),
);

ProfitStockExpensesDto _$ProfitStockExpensesDtoFromJson(Map<String, dynamic> json) => ProfitStockExpensesDto(
  amount: json['amount'] == null ? 0 : _n(json['amount']),
  carsCount: json['cars_count'] == null ? 0 : _n(json['cars_count']),
);

ProfitReportDto _$ProfitReportDtoFromJson(Map<String, dynamic> json) => ProfitReportDto(
  from: dateOrNull(json['from']),
  to: dateOrNull(json['to']),
  currency: json['currency'] == null ? 'USD' : ProfitReportDto._currency(json['currency']),
  totals: ProfitFiguresDto._fromAny(_self(json, 'totals')),
  legacyCount: json['legacy_count'] == null ? 0 : _n(json['legacy_count']),
  cash: json['cash'] == null ? const ProfitCashDto() : ProfitCashDto._fromAny(json['cash']),
  stockExpenses: json['stock_expenses'] == null ? const ProfitStockExpensesDto() : ProfitStockExpensesDto._fromAny(json['stock_expenses']),
  byMonth: json['by_month'] == null ? const [] : _months(json['by_month']),
);
