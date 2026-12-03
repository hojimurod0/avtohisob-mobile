import 'package:equatable/equatable.dart';

enum PaymentKind { down, installment, cash }

enum PaymentMethod { cash, card, transfer }

extension PaymentKindLabel on PaymentKind {
  String get label => switch (this) {
    PaymentKind.down => 'Boshlang‘ich to‘lov',
    PaymentKind.installment => 'Oylik to‘lov',
    PaymentKind.cash => 'Naqd sotuv',
  };
}

extension PaymentMethodLabel on PaymentMethod {
  String get label => switch (this) {
    PaymentMethod.cash => 'Naqd',
    PaymentMethod.card => 'Karta',
    PaymentMethod.transfer => 'O‘tkazma',
  };
}

class Payment extends Equatable {
  const Payment({
    this.id,
    required this.saleId,
    required this.date,
    required this.amount,
    required this.kind,
    this.method = PaymentMethod.cash,
    this.note = '',
    this.currency = 'UZS',
    this.exchangeRate = 1.0,
    this.contractAmount,
    this.isVoided = false,
    this.voidReason = '',
    this.voidedAt,
    this.receiptNumber = '',
    this.createdByName = '',
  });

  final int? id;
  final int saleId;
  final DateTime date;
  final int amount;
  final PaymentKind kind;
  final PaymentMethod method;
  final String note;
  final String currency;
  final double exchangeRate;
  final int? contractAmount;
  final bool isVoided;
  final String voidReason;
  final DateTime? voidedAt;
  final String receiptNumber;

  /// Kim qabul qilgan (eski yozuvlarda bo'sh) — egasi ko'radi.
  final String createdByName;

  /// Shartnoma valyutasidagi hisoblangan summa
  int get effectiveAmount => contractAmount ?? amount;

  /// Faqat oylik to'lovni va bekor qilinmagan to'lovni bekor qilish mumkin.
  bool get isDeletable => kind == PaymentKind.installment && !isVoided;

  Payment copyWithVoid({required String reason, required DateTime at}) => Payment(
    id: id,
    saleId: saleId,
    date: date,
    amount: amount,
    kind: kind,
    method: method,
    note: note,
    currency: currency,
    exchangeRate: exchangeRate,
    contractAmount: contractAmount,
    isVoided: true,
    voidReason: reason,
    voidedAt: at,
    receiptNumber: receiptNumber,
    createdByName: createdByName,
  );

  @override
  List<Object?> get props => [
    id,
    saleId,
    date,
    amount,
    kind,
    method,
    note,
    currency,
    exchangeRate,
    contractAmount,
    isVoided,
    voidReason,
    voidedAt,
    receiptNumber,
    createdByName,
  ];
}
