import '../../../../core/network/json_parsers.dart' show apiDate;
import '../../../../core/utils/dates.dart';
import '../../../../core/utils/format.dart';
import '../entities/payment.dart';
import '../entities/sale.dart';
import 'installment.dart';

/// Shartnomani tahrirlash (O-2): forma qiymatlari, tekshiruv, serverga so'rov va yangi jadval ko'rinishi.
/// Sof funksiyalar. Qoidalar va matnlar backend `sales-update.ts` va veb `lib/saleEdit.ts` bilan aynan bir xil.

const _maxMonths = 120;
const _maxFirstDueMonths = 3;

class SaleEditForm {
  const SaleEditForm({
    required this.buyerName,
    required this.phone,
    required this.price,
    required this.down,
    required this.actualDown,
    required this.months,
    required this.firstDue,
    required this.rows,
  });

  factory SaleEditForm.fromSale(Sale sale) => SaleEditForm(
    buyerName: sale.buyerName,
    phone: cleanPhoneDigits(sale.buyerPhone),
    price: sale.price,
    down: sale.downPayment,
    actualDown: sale.actualDownPayment,
    months: sale.months,
    firstDue: dateOnly(sale.firstDue),
    rows: sale.customSchedule.isEmpty ? null : List.of(sale.customSchedule),
  );

  final String buyerName;

  /// Telefonning 9 ta raqami ("+998" siz); bo'sh — telefon yo'q.
  final String phone;
  final int price;

  /// Kelishilgan boshlang'ich to'lov.
  final int down;

  /// Amalda olingan boshlang'ich: `null` — kelishilgani to'liq olingan.
  final int? actualDown;
  final int months;
  final DateTime firstDue;

  /// Qo'lda kiritilgan jadval; `null` — oylar teng bo'linadi.
  final List<ScheduleRow>? rows;

  SaleEditForm copyWith({
    String? buyerName,
    String? phone,
    int? price,
    int? down,
    int? Function()? actualDown,
    int? months,
    DateTime? firstDue,
    List<ScheduleRow>? Function()? rows,
  }) => SaleEditForm(
    buyerName: buyerName ?? this.buyerName,
    phone: phone ?? this.phone,
    price: price ?? this.price,
    down: down ?? this.down,
    actualDown: actualDown != null ? actualDown() : this.actualDown,
    months: months ?? this.months,
    firstDue: firstDue ?? this.firstDue,
    rows: rows != null ? rows() : this.rows,
  );
}

/// "Amalda olingan" maydoni: kelishilganiga teng bo'lsa — to'liq olingan (`null`).
int? actualDownFromInput(int value, int down) => value == down ? null : value;

/// Yangi birinchi to'lov sanasi: sotuv kunidan keyin va 3 oy ichida (sotish formasidagi qoida).
String? firstDueError(DateTime due, DateTime saleDate) {
  final sale = dateOnly(saleDate);
  if (!dateOnly(due).isAfter(sale)) return 'Birinchi to‘lov sanasi sotuv kunidan keyin bo‘lishi kerak';
  if (dateOnly(due).isAfter(addMonths(sale, _maxFirstDueMonths))) return 'Birinchi to‘lov sotuvdan 3 oy ichida bo‘lishi kerak';
  return null;
}

bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

bool _sameRows(List<ScheduleRow>? a, List<ScheduleRow>? b) {
  if (a == null || b == null) return a == b;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (!_sameDay(a[i].dueDate, b[i].dueDate) || a[i].amount != b[i].amount) return false;
  }
  return true;
}

int _sum(List<ScheduleRow> rows) => rows.fold(0, (s, r) => s + r.amount);

/// `PATCH /sales/:id` tanasi: faqat o'zgargan maydonlar. Bo'sh — saqlashga hech narsa yo'q.
Map<String, Object?> buildSalePatch(Sale sale, SaleEditForm form) {
  final init = SaleEditForm.fromSale(sale);
  final p = <String, Object?>{};
  final name = form.buyerName.trim();
  if (name != sale.buyerName.trim()) p['buyer_name'] = name;
  final digits = cleanPhoneDigits(form.phone);
  final phone = digits.length == 9 ? '+998$digits' : '';
  if (phone != sale.buyerPhone) p['buyer_phone'] = phone;
  if (form.price != init.price) p['price'] = form.price;
  if (!sale.isPlan) return p;

  if (form.down != init.down) p['down_payment'] = form.down;
  if (form.actualDown != init.actualDown) p['actual_down_payment'] = form.actualDown;
  final rows = form.rows;
  if (rows != null) {
    if (!_sameRows(rows, init.rows)) {
      p['schedule'] = [
        for (final r in rows) {'due_date': apiDate(r.dueDate), 'amount': r.amount},
      ];
      p['months'] = rows.length;
      if (rows.isNotEmpty) p['first_due_date'] = apiDate(rows.first.dueDate);
    }
  } else {
    // Qo'lda kiritilgan jadvaldan teng bo'linishga qaytish: muddat va birinchi sana aniq yuboriladi.
    if (init.rows != null) p['schedule'] = <Object>[];
    if (init.rows != null || form.months != init.months) p['months'] = form.months;
    if (init.rows != null || !_sameDay(form.firstDue, init.firstDue)) p['first_due_date'] = apiDate(form.firstDue);
  }
  return p;
}

typedef SaleEditPreview = ({Sale sale, List<Payment> payments, SaleSummary summary});

/// Saqlashdan oldin: yangi shartlar va saqlanib qolgan to'lovlar bilan shartnoma qanday ko'rinadi.
/// Boshlang'ich (naqd sotuvda — naqd) to'lov yozuvi tuzatilgan summaga tenglashadi (server ham shunday qiladi).
SaleEditPreview previewSaleEdit(Sale sale, SaleEditForm form, List<Payment> payments, {DateTime? asOf}) {
  final plan = sale.isPlan;
  final init = SaleEditForm.fromSale(sale);
  final rows = plan && form.rows != null && form.rows!.isNotEmpty ? form.rows! : null;
  final calc = calculatePlan(price: form.price, downPayment: form.down, months: form.months, ratePercent: 0, currency: 'USD');
  final next = Sale(
    id: sale.id,
    carId: sale.carId,
    buyerName: sale.buyerName,
    buyerPhone: sale.buyerPhone,
    type: sale.type,
    saleDate: sale.saleDate,
    price: form.price,
    downPayment: plan ? form.down : sale.downPayment,
    actualDownPayment: plan ? form.actualDown : sale.actualDownPayment,
    months: plan ? (rows?.length ?? form.months) : sale.months,
    firstDueDate: !plan
        ? sale.firstDueDate
        : rows != null
        ? rows.first.dueDate
        : (_sameDay(form.firstDue, init.firstDue) && init.rows == null ? sale.firstDueDate : form.firstDue),
    monthlyPayment: !plan ? sale.monthlyPayment : (rows?.first.amount ?? calc.monthly),
    lastPayment: !plan ? sale.lastPayment : (rows?.last.amount ?? calc.lastMonthly),
    financed: !plan ? sale.financed : (rows != null ? _sum(rows) : calc.financed),
    customSchedule: rows ?? const [],
    currency: sale.currency,
    isLegacy: sale.isLegacy,
    createdAt: sale.createdAt,
  );

  final syncInitial = plan ? form.down != init.down || form.actualDown != init.actualDown : form.price != init.price;
  var list = payments;
  if (syncInitial) {
    final kind = plan ? PaymentKind.down : PaymentKind.cash;
    final target = plan ? (form.actualDown ?? form.down) : form.price;
    final initial = payments.where((p) => !p.isVoided && p.kind == kind).firstOrNull;
    if (initial != null && target == 0) {
      list = [for (final p in payments) if (!identical(p, initial)) p];
    } else if (initial != null) {
      list = [
        for (final p in payments)
          if (identical(p, initial))
            Payment(id: p.id, saleId: p.saleId, date: p.date, amount: target, kind: p.kind, method: p.method, currency: p.currency)
          else
            p,
      ];
    } else if (target > 0) {
      list = [...payments, Payment(saleId: sale.id ?? 0, date: sale.saleDate, amount: target, kind: kind, currency: sale.currency)];
    }
  }
  return (sale: next, payments: list, summary: summarizeSale(next, list, asOf: asOf));
}

/// Maydon kaliti → xato matni. Bo'sh — hammasi to'g'ri. Kalitlar vebdagi bilan bir xil.
Map<String, String> validateSaleEdit(Sale sale, SaleEditForm form, List<Payment> payments) {
  final e = <String, String>{};
  final init = SaleEditForm.fromSale(sale);
  final name = form.buyerName.trim();
  if (name.isEmpty) {
    e['buyer'] = 'Xaridor ismini kiriting';
  } else if (RegExp(r'\p{L}', unicode: true).allMatches(name).length < 3) {
    e['buyer'] = 'Xaridor ismini to‘liq kiriting (kamida 3 ta harf)';
  }
  final digits = cleanPhoneDigits(form.phone);
  if (digits.isNotEmpty && digits.length != 9) e['phone'] = 'Telefon raqamini to‘liq kiriting';
  if (form.price <= 0) e['price'] = 'Sotuv narxini kiriting';

  if (sale.isPlan) {
    if (form.down < 0 || (form.price > 0 && form.down >= form.price)) e['down'] = 'Boshlang‘ich to‘lov sotuv narxidan kam bo‘lishi kerak';
    if (form.actualDown != null && form.actualDown! > form.down) {
      e['actualDown'] = 'Amalda olingan boshlang‘ich to‘lov kelishilganidan ko‘p bo‘lishi mumkin emas';
    }
    final rows = form.rows;
    if (rows != null) {
      final financed = form.price - form.down;
      if (rows.isEmpty || rows.length > _maxMonths) {
        e['rows'] = 'Muddat 1 oydan $_maxMonths oygacha bo‘lishi kerak';
      } else if (rows.any((r) => r.amount <= 0)) {
        e['rows'] = 'Har bir oy summasi musbat bo‘lishi kerak';
      } else if ([for (var i = 1; i < rows.length; i++) i].any((i) => !rows[i].dueDate.isAfter(rows[i - 1].dueDate))) {
        e['rows'] = 'To‘lov sanalari ketma-ket o‘sib borishi kerak';
      } else if (_sum(rows) != financed) {
        e['rows'] = 'Oylar yig‘indisi (${formatMoney(_sum(rows))}) qoldiqqa (${formatMoney(financed)}) teng bo‘lishi kerak';
      } else if (!_sameDay(rows.first.dueDate, init.firstDue)) {
        final f = firstDueError(rows.first.dueDate, sale.saleDate);
        if (f != null) e['rows'] = f;
      }
    } else {
      if (form.months < 1 || form.months > _maxMonths) e['months'] = 'Muddat 1 oydan $_maxMonths oygacha bo‘lishi kerak';
      if (!_sameDay(form.firstDue, init.firstDue)) {
        final f = firstDueError(form.firstDue, sale.saleDate);
        if (f != null) e['firstDue'] = f;
      }
    }
  }

  if (e.isEmpty) {
    final s = previewSaleEdit(sale, form, payments).summary;
    if (s.paid > s.total) {
      e['total'] = 'Yangi shartnoma summasi (${formatMoney(s.total)}) allaqachon to‘langan summadan (${formatMoney(s.paid)}) kam bo‘lishi mumkin emas';
    }
  }
  return e;
}
