import 'package:equatable/equatable.dart';

/// Guruhlangan to'lov xabari ichidagi bitta to'lov (`type: payment_group`, `items[]`).
class NotificationPaymentItem extends Equatable {
  const NotificationPaymentItem({required this.amount, this.createdAt, this.receiptNumber = ''});

  final int amount;
  final DateTime? createdAt;
  final String receiptNumber;

  @override
  List<Object?> get props => [amount, createdAt, receiptNumber];
}

/// Serverdan kelgan bildirishnoma (`GET /notifications`).
class AppNotification extends Equatable {
  const AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    required this.isRead,
    this.saleId,
    this.createdAt,
    this.count = 0,
    this.total = 0,
    this.items = const [],
  });

  /// Server ID (UUID).
  final String id;
  final String title;
  final String body;

  /// Masalan: overdue, due_today, payment, payment_group, sale.
  final String type;
  final bool isRead;

  /// Bog'liq shartnoma (ilovadagi ichki ID). Bo'lmasa null.
  final int? saleId;
  final DateTime? createdAt;

  /// `payment_group` uchun: to'lovlar soni, jami summa va to'lovlar ro'yxati (server guruhlagan).
  final int count;
  final int total;
  final List<NotificationPaymentItem> items;

  bool get isServerGroup => type.toLowerCase() == 'payment_group';

  AppNotification copyWith({bool? isRead}) => AppNotification(
    id: id,
    title: title,
    body: body,
    type: type,
    isRead: isRead ?? this.isRead,
    saleId: saleId,
    createdAt: createdAt,
    count: count,
    total: total,
    items: items,
  );

  @override
  List<Object?> get props => [id, title, body, type, isRead, saleId, createdAt, count, total, items];
}
