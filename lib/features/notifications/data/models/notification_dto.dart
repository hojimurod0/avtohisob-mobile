import '../../../../core/network/json_parsers.dart';
import '../../domain/entities/app_notification.dart';

/// `GET /notifications` ro'yxatidagi bitta yozuv.
/// Maydon nomlari server versiyasiga qarab farq qilishi mumkin — ikkala variant ham o'qiladi.
class NotificationDto {
  const NotificationDto({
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

  factory NotificationDto.fromJson(Map<String, dynamic> json) {
    final data = json['data'] is Map ? Map<String, dynamic>.from(json['data'] as Map) : const <String, dynamic>{};
    final sale = json['sale_id'] ?? data['sale_id'];
    return NotificationDto(
      id: strFrom(json['id']),
      title: strFrom(json['title']),
      body: strFrom(json['body'] ?? json['message'] ?? json['text']),
      type: strFrom(json['type'] ?? data['type']),
      isRead: boolFrom(json['is_read'] ?? json['read']) || json['read_at'] != null,
      saleId: sale == null || '$sale'.isEmpty ? null : '$sale',
      createdAt: dateTimeOrNull(json['created_at']),
      count: intOrNull(json['count']) ?? 0,
      total: intOrNull(json['total']) ?? 0,
      items: [
        for (final i in (json['items'] is List ? json['items'] as List : const []))
          if (i is Map)
            NotificationPaymentItem(
              amount: intOrNull(i['amount']) ?? 0,
              createdAt: dateTimeOrNull(i['created_at'] ?? i['date']),
              receiptNumber: strFrom(i['receipt_number']),
            ),
      ],
    );
  }

  final String id;
  final String title;
  final String body;
  final String type;
  final bool isRead;
  final String? saleId;
  final DateTime? createdAt;
  final int count;
  final int total;
  final List<NotificationPaymentItem> items;

  AppNotification toEntity() => AppNotification(
    id: id,
    title: title.isEmpty ? 'AvtoSavdo' : title,
    body: body,
    type: type,
    isRead: isRead,
    saleId: saleId == null ? null : IdRegistry.toInt(saleId!),
    createdAt: createdAt,
    count: count,
    total: total,
    items: items,
  );

  /// Vaqt bilan (`2026-10-18T09:00:00Z`) — mahalliy vaqtga o'tkaziladi.
  static DateTime? dateTimeOrNull(Object? v) {
    if (v == null) return null;
    return DateTime.tryParse(v.toString())?.toLocal();
  }
}
