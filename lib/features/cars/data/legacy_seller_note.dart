/// v1.6.0 gacha "Kimdan olindi" telefonda izoh qatori sifatida saqlangan:
/// "Kimdan olindi: Ism · +998 90 123 45 67". Endi u serverda (`seller_name` / `seller_phone`);
/// bu funksiya faqat telefonda qolgan eski yozuvlarni bir marta serverga ko'chirish uchun o'qiydi.
({String name, String phone}) parseLegacySellerNote(String note) {
  const prefix = 'Kimdan olindi: ';
  final line = note.split('\n').where((l) => l.startsWith(prefix)).firstOrNull?.substring(prefix.length) ?? '';
  final parts = line.split(' · ').map((p) => p.trim()).where((p) => p.isNotEmpty);
  return (name: parts.where((p) => !p.startsWith('+')).firstOrNull ?? '', phone: parts.where((p) => p.startsWith('+')).firstOrNull ?? '');
}
