import 'package:json_annotation/json_annotation.dart';

import '../../domain/entities/payment.dart';
import '../../domain/entities/sale.dart';
import '../../../../core/network/json_parsers.dart';

part 'sale_dto.g.dart';

/// Sotuv ichidagi qisqa mashina ma'lumoti.
@JsonSerializable(fieldRename: FieldRename.snake, createToJson: false)
class SaleCarDto {
  const SaleCarDto({this.id, required this.model, required this.plate, this.year});

  @JsonKey(fromJson: intOrNull)
  final int? id;
  @JsonKey(fromJson: strFrom)
  final String model;
  @JsonKey(fromJson: strFrom)
  final String plate;
  @JsonKey(fromJson: intOrNull)
  final int? year;

  factory SaleCarDto.fromJson(Map<String, dynamic> json) => _$SaleCarDtoFromJson(json);
}

/// `GET /sales`, `GET /sales/:id` javobidagi shartnoma.
/// Qarz/jadval ilovaning o'zida to'lovlardan hisoblanadi (summary ishlatilmaydi) —
/// formulalar backend bilan bir xil (BACKEND_TZ 6-bo'lim).
@JsonSerializable(fieldRename: FieldRename.snake, createToJson: false)
class SaleDto {
  const SaleDto({
    required this.id,
    this.carId,
    this.car,
    required this.buyerName,
    required this.buyerPhone,
    required this.passportPhoto,
    this.passportPhotoBack = '',
    this.passportPinfl = '',
    this.passportNumber = '',
    required this.type,
    this.saleDate,
    required this.price,
    required this.downPayment,
    this.actualDownPayment,
    required this.months,
    this.firstDueDate,
    required this.monthlyPayment,
    required this.lastPayment,
    required this.financed,
    required this.note,
    required this.status,
    this.isLegacy = false,
    this.schedule = const [],
    this.createdAt,
    this.createdBy = '',
    this.publicLink = '',
    this.cancel,
  });

  @JsonKey(fromJson: intFrom)
  final int id;
  @JsonKey(fromJson: intOrNull)
  final int? carId;
  final SaleCarDto? car;
  @JsonKey(fromJson: strFrom)
  final String buyerName;
  @JsonKey(fromJson: strFrom)
  final String buyerPhone;
  @JsonKey(fromJson: strFrom)
  final String passportPhoto;
  @JsonKey(fromJson: strFrom)
  final String passportPhotoBack;
  @JsonKey(fromJson: strFrom)
  final String passportPinfl;
  @JsonKey(fromJson: strFrom)
  final String passportNumber;
  @JsonKey(fromJson: strFrom)
  final String type;
  @JsonKey(fromJson: dateOrNull)
  final DateTime? saleDate;
  @JsonKey(fromJson: intFrom)
  final int price;
  @JsonKey(fromJson: intFrom)
  final int downPayment;
  @JsonKey(fromJson: intOrNull)
  final int? actualDownPayment;
  @JsonKey(fromJson: intFrom)
  final int months;
  @JsonKey(fromJson: dateOrNull)
  final DateTime? firstDueDate;
  @JsonKey(fromJson: intFrom)
  final int monthlyPayment;
  @JsonKey(fromJson: intFrom)
  final int lastPayment;
  @JsonKey(fromJson: intFrom)
  final int financed;
  @JsonKey(fromJson: strFrom)
  final String note;
  @JsonKey(fromJson: strFrom)
  final String status;

  /// "Avvalgi mashinalar" shartnomasi (backend v1.6.0).
  @JsonKey(fromJson: _boolFrom)
  final bool isLegacy;

  /// Qo'lda kiritilgan oylik reja: `[{number, due_date, amount}]` (bo'sh — oylar teng).
  @JsonKey(fromJson: _scheduleFrom)
  final List<ScheduleRow> schedule;
  @JsonKey(fromJson: dateOrNull)
  final DateTime? createdAt;

  /// `created_by: {id, name} | null` — kim kiritgani (ismi).
  @JsonKey(fromJson: createdByName)
  final String createdBy;

  /// `public_link: {token, created_at} | null` — mijozga ochiq havola tokeni.
  @JsonKey(fromJson: _publicLinkToken)
  final String publicLink;

  /// M-1: `cancel: {refund_amount, refund_date, kept_amount, reason, by} | null` — faqat bekor qilinganda.
  @JsonKey(fromJson: saleCancelFrom)
  final SaleCancel? cancel;

  factory SaleDto.fromJson(Map<String, dynamic> json) => _$SaleDtoFromJson(json);

  bool get isCancelled => status.toLowerCase() == 'cancelled';

  Sale toEntity() {
    final isPlan = type.toLowerCase() == 'plan';
    final date = saleDate ?? createdAt ?? DateTime.now();
    final tags = _NoteTags.parse(note);
    return Sale(
      id: id,
      carId: carId ?? car?.id ?? 0,
      buyerName: buyerName,
      buyerPhone: buyerPhone,
      passportPhoto: passportPhoto,
      passportPhotoBack: passportPhotoBack,
      passportPinfl: passportPinfl.isNotEmpty ? passportPinfl : tags.pinfl,
      passportNumber: passportNumber.isNotEmpty ? passportNumber : tags.docNumber,
      type: isPlan ? SaleType.plan : SaleType.cash,
      saleDate: date,
      price: price,
      downPayment: isPlan ? downPayment : price,
      actualDownPayment: actualDownPayment,
      months: isPlan ? months : 0,
      firstDueDate: firstDueDate,
      monthlyPayment: monthlyPayment,
      lastPayment: lastPayment,
      financed: financed,
      note: tags.text,
      isLegacy: isLegacy || tags.legacy,
      customSchedule: !isPlan ? const [] : (schedule.isNotEmpty ? schedule : tags.schedule),
      createdAt: createdAt ?? date,
      createdByName: createdBy,
      publicLinkToken: publicLink,
      // Eski server `cancel` yubormasa ham bekor qilingan holat saqlanadi (summa noma'lum).
      cancel: cancel ?? (isCancelled ? const SaleCancel() : null),
    );
  }
}

/// `{id, name}` dan ism; null yoki boshqa shakl — bo'sh.
String createdByName(Object? v) => v is Map ? strFrom(v['name']).trim() : '';

/// `cancel` bloki; null yoki boshqa shakl — null.
SaleCancel? saleCancelFrom(Object? v) {
  if (v is! Map) return null;
  final refund = v['refund_amount'];
  return SaleCancel(
    refundAmount: refund == null ? null : intFrom(refund),
    refundDate: dateOrNull(v['refund_date']),
    keptAmount: intFrom(v['kept_amount']),
    reason: strFrom(v['reason']).trim(),
    by: strFrom(v['by']).trim(),
  );
}

String _publicLinkToken(Object? v) => v is Map ? strFrom(v['token']).trim() : '';

bool _boolFrom(Object? v) => v == true || v == 1 || v == 'true';

List<ScheduleRow> _scheduleFrom(Object? v) {
  if (v is! List) return const [];
  final rows = <({int n, ScheduleRow row})>[];
  for (final e in v.whereType<Map<String, dynamic>>()) {
    final due = dateOrNull(e['due_date']);
    if (due == null) continue;
    rows.add((n: intFrom(e['number']), row: (dueDate: due, amount: intFrom(e['amount']))));
  }
  rows.sort((a, b) => a.n.compareTo(b.n));
  return [for (final r in rows) r.row];
}

/// Sayt backend yangilanguncha izohga xizmat belgilarini yozadi: `[[PASPORT AD1234567;50208037340059]]`,
/// `[[AVVALGI]]`, `[[JADVAL ...]]`. Pasport raqamlari ajratib olinadi, belgilar izoh matnidan olib tashlanadi.
class _NoteTags {
  const _NoteTags(this.text, this.docNumber, this.pinfl, {this.legacy = false, this.schedule = const []});

  final String text;
  final String docNumber;
  final String pinfl;

  /// Eski yozuvlar: `[[AVVALGI]]` belgisi (backend v1.6.0 gacha sayt shunday yozgan).
  final bool legacy;

  /// Eski yozuvlar: `[[JADVAL 2023-02-01:500;2023-03-01:500]]`.
  final List<ScheduleRow> schedule;

  static final _schedule = RegExp(r'\[\[JADVAL ([^\]]*)\]\]');
  static final _passport = RegExp(r'\[\[PASPORT ([A-Z0-9]*);(\d*)\]\]');
  static final _any = RegExp(r'\[\[[^\]]*\]\]');

  static _NoteTags parse(String note) {
    if (!note.contains('[[')) return _NoteTags(note, '', '');
    final m = _passport.firstMatch(note);
    final text = note.replaceAll(_any, '').split('\n').where((l) => l.trim().isNotEmpty).join('\n').trim();
    final rows = <ScheduleRow>[];
    for (final part in (_schedule.firstMatch(note)?.group(1) ?? '').split(';')) {
      final kv = part.split(':');
      final due = kv.length == 2 ? DateTime.tryParse(kv[0]) : null;
      final amount = kv.length == 2 ? int.tryParse(kv[1]) : null;
      if (due != null && amount != null && amount >= 0) rows.add((dueDate: DateTime(due.year, due.month, due.day), amount: amount));
    }
    return _NoteTags(text, m?.group(1) ?? '', m?.group(2) ?? '', legacy: note.contains('[[AVVALGI]]'), schedule: rows);
  }
}

/// `POST /sales` so'rov tanasi. Oylik summa va jadvalni server o'zi hisoblaydi.
@JsonSerializable(fieldRename: FieldRename.snake, createFactory: false, includeIfNull: false)
class SaleRequestDto {
  const SaleRequestDto({
    required this.carId,
    required this.buyerName,
    this.buyerPhone,
    this.passportPinfl,
    this.passportNumber,
    required this.type,
    required this.saleDate,
    required this.price,
    this.downPayment,
    this.actualDownPayment,
    this.months,
    this.firstDueDate,
    this.note,
  });

  factory SaleRequestDto.fromEntity(Sale s) {
    final plan = s.isPlan;
    return SaleRequestDto(
      carId: s.carId,
      buyerName: s.buyerName.trim(),
      buyerPhone: apiPhone(s.buyerPhone),
      passportPinfl: s.passportPinfl.isEmpty ? null : s.passportPinfl,
      passportNumber: s.passportNumber.isEmpty ? null : s.passportNumber,
      type: plan ? 'plan' : 'cash',
      saleDate: apiDate(s.saleDate),
      price: s.price,
      downPayment: plan ? s.downPayment : null,
      actualDownPayment: plan ? (s.actualDownPayment ?? s.downPayment) : null,
      months: plan ? s.months : null,
      firstDueDate: plan ? apiDateOrNull(s.firstDue) : null,
      note: s.note.trim().isEmpty ? null : s.note.trim(),
    );
  }

  final int carId;
  final String buyerName;
  final String? buyerPhone;
  final String? passportPinfl;
  final String? passportNumber;
  final String type;
  final String saleDate;
  final int price;
  final int? downPayment;
  final int? actualDownPayment;
  final int? months;
  final String? firstDueDate;
  final String? note;

  Map<String, dynamic> toJson() => {..._$SaleRequestDtoToJson(this), 'car_id': IdRegistry.toUuid(carId)};
}

/// To'lov (`GET /payments`, `GET /sales/:id/payments`).
@JsonSerializable(fieldRename: FieldRename.snake, createToJson: false)
class PaymentDto {
  const PaymentDto({
    required this.id,
    required this.saleId,
    required this.date,
    required this.amount,
    required this.kind,
    required this.method,
    required this.note,
    this.contractAmount,
    required this.receiptNumber,
    required this.isVoided,
    required this.voidReason,
    this.voidedAt,
    this.createdBy = '',
  });

  @JsonKey(fromJson: intFrom)
  final int id;
  @JsonKey(fromJson: intFrom)
  final int saleId;
  @JsonKey(fromJson: dateFrom)
  final DateTime date;
  @JsonKey(fromJson: intFrom)
  final int amount;
  @JsonKey(fromJson: strFrom)
  final String kind;
  @JsonKey(fromJson: strFrom)
  final String method;
  @JsonKey(fromJson: strFrom)
  final String note;
  @JsonKey(fromJson: intOrNull)
  final int? contractAmount;
  @JsonKey(fromJson: strFrom)
  final String receiptNumber;
  @JsonKey(fromJson: boolFrom)
  final bool isVoided;
  @JsonKey(fromJson: strFrom)
  final String voidReason;
  @JsonKey(fromJson: dateOrNull)
  final DateTime? voidedAt;
  @JsonKey(fromJson: createdByName)
  final String createdBy;

  factory PaymentDto.fromJson(Map<String, dynamic> json) => _$PaymentDtoFromJson(json);

  Payment toEntity() => Payment(
    id: id,
    saleId: saleId,
    date: date,
    amount: amount,
    kind: switch (kind.toLowerCase()) {
      'down' => PaymentKind.down,
      'cash' => PaymentKind.cash,
      _ => PaymentKind.installment,
    },
    method: switch (method.toLowerCase()) {
      'card' => PaymentMethod.card,
      'transfer' => PaymentMethod.transfer,
      _ => PaymentMethod.cash,
    },
    note: note,
    contractAmount: contractAmount,
    isVoided: isVoided,
    voidReason: voidReason,
    voidedAt: voidedAt,
    receiptNumber: receiptNumber,
    createdByName: createdBy,
  );
}

/// `POST /sales/:id/payments` so'rov tanasi.
@JsonSerializable(fieldRename: FieldRename.snake, createFactory: false, includeIfNull: false)
class PaymentRequestDto {
  const PaymentRequestDto({required this.amount, required this.date, required this.method, this.note});

  factory PaymentRequestDto.fromEntity(Payment p) =>
      PaymentRequestDto(amount: p.amount, date: apiDate(p.date), method: p.method.name, note: p.note.trim().isEmpty ? null : p.note.trim());

  final int amount;
  final String date;
  final String method;
  final String? note;

  Map<String, dynamic> toJson() => _$PaymentRequestDtoToJson(this);
}
