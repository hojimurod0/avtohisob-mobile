// M-1: sotuvni bekor qilish — mijozga qaytarilgan va ushlab qolingan pul (backend `sales-cancel.ts` bilan bir xil).
import '../../../../core/utils/format.dart';

/// Qaytarilgan summa xatosi: 0 … to'langan. `null` — to'g'ri.
String? refundError(int paid, int? refund) {
  if (refund == null || refund < 0) return 'Summa 0 dan kam bo‘lmasin';
  if (refund > paid) return 'To‘langan summadan (${formatMoney(paid)}) oshmasin';
  return null;
}

/// Ushlab qolingan = to'langan − qaytarilgan (manfiy emas).
int keptOf(int paid, int refund) => paid - refund < 0 ? 0 : paid - refund;

/// "Bekor qilingan · qaytarildi $X · ushlab qolindi $Y"; summa noma'lum (eski/avvalgi) — faqat "Bekor qilingan".
String cancelLine(int? refund, int kept) =>
    refund == null ? 'Bekor qilingan' : 'Bekor qilingan · qaytarildi ${formatMoney(refund)} · ushlab qolindi ${formatMoney(kept)}';
