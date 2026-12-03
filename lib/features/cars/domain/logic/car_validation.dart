import '../../../../core/error/app_failure.dart';
import '../../../../core/utils/format.dart';
import '../entities/car.dart';

enum CarField { model, year, price, plate, color, mileage }

/// Bir nechta maydondagi xatolar. [message] birinchi xatoni ko'rsatadi,
/// [fields] esa formada har bir maydon ostida ko'rsatish uchun.
class CarValidationFailure extends AppFailure {
  CarValidationFailure(this.fields) : super(fields.values.first);

  final Map<CarField, String> fields;
}

const _maxPrice = 100000000000; // 100 mlrd so'm

/// Rang nomi uzunligi (server bilan bir xil).
const carColorMaxLength = 30;

/// Probegning yuqori chegarasi (km).
const carMileageMax = 5000000;

/// Mashina ma'lumotlarini tekshiradi. [others] berilsa, takroriy raqam ham tekshiriladi.
Map<CarField, String> validateCar(Car car, {List<Car> others = const []}) {
  final errors = <CarField, String>{};
  final model = car.model.trim();
  if (model.isEmpty) {
    errors[CarField.model] = 'Mashina nomini kiriting';
  } else if (model.length < 2) {
    errors[CarField.model] = 'Nomi juda qisqa';
  }

  final year = car.year;
  if (year != null && (year < 1950 || year > DateTime.now().year + 1)) {
    errors[CarField.year] = '1950–${DateTime.now().year + 1}';
  }

  // Sotish narxi ixtiyoriy: 0 — hali belgilanmagan, narx sotish paytida kiritiladi.
  if (car.price < 0) {
    errors[CarField.price] = 'Narx manfiy bo‘lmaydi';
  } else if (car.price > _maxPrice) {
    errors[CarField.price] = 'Narx juda katta';
  }

  if (car.color.trim().length > carColorMaxLength) {
    errors[CarField.color] = 'Rangi $carColorMaxLength belgidan oshmasin';
  }

  final mileage = car.mileage;
  if (mileage != null && (mileage < 0 || mileage > carMileageMax)) {
    errors[CarField.mileage] = mileage < 0 ? 'Probeg manfiy bo‘lmaydi' : 'Probeg juda katta';
  }

  final plate = normalizePlate(car.plate);
  // Raqamsiz yoki tranzit raqamli mashina: format tekshirilmaydi.
  if (plate.isNotEmpty && !isSpecialPlate(car.plate)) {
    final formatError = validateUzPlate(plate);
    if (formatError != null) {
      errors[CarField.plate] = formatError;
    } else if (others.any((c) => c.id != car.id && c.inStock && normalizePlate(c.plate) == plate)) {
      errors[CarField.plate] = 'Bu davlat raqamli mashina omborda bor';
    }
  }

  return errors;
}

/// Raqamsiz mashina belgisi. Server raqamni majburiy so'raydi va omborda bir xil raqamli ikkita
/// mashinaga ruxsat bermaydi — shuning uchun har bir raqamsiz mashina serverga noyob qiymat bilan
/// yuboriladi: "RAQAMSIZ" + qisqa kod ([newNoPlateValue]). Ilovada hammasi "Raqamsiz" ko'rinadi.
const noPlateValue = 'RAQAMSIZ';

/// Raqamsiz mashina: "RAQAMSIZ" yoki "RAQAMSIZK9X2QA" (noyob kodli).
bool isNoPlate(String plate) => normalizePlate(plate).startsWith(noPlateValue);

/// Yangi raqamsiz mashina uchun noyob qiymat: "RAQAMSIZ" + 6 belgi (jami 14 belgi, faqat harf va raqam).
String newNoPlateValue() {
  final code = DateTime.now().microsecondsSinceEpoch.toRadixString(36).toUpperCase();
  return '$noPlateValue${code.substring(code.length - 6)}';
}

/// Tranzit raqam oldidagi belgi: "TRANZIT T123456".
const transitPrefix = 'TRANZIT';

/// Oddiy O'zbekiston raqami emas: raqamsiz yoki tranzit.
bool isSpecialPlate(String plate) {
  final p = normalizePlate(plate);
  return isNoPlate(p) || p.startsWith(transitPrefix);
}

/// O'zbekiston hudud kodlari (davlat raqamining chap qismi).
const uzPlateRegions = {'01', '10', '20', '25', '30', '40', '50', '60', '70', '75', '80', '85', '90', '95'};

/// Jismoniy shaxs: 01 A 123 BC  (hudud, 1 harf, 3 raqam, 2 harf).
final _personPlate = RegExp(r'^\d{2}[A-Z]\d{3}[A-Z]{2}$');

/// Yuridik shaxs: 01 123 ABC  (hudud, 3 raqam, 3 harf).
final _companyPlate = RegExp(r'^\d{2}\d{3}[A-Z]{3}$');

/// Davlat raqamini tekshiradi ([plate] — bo'sh joysiz, katta harflarda). Xato bo'lsa matn.
String? validateUzPlate(String plate) {
  if (plate.isEmpty) return 'Davlat raqamini kiriting';
  if (plate.length < 2 || !uzPlateRegions.contains(plate.substring(0, 2))) {
    return 'Hudud kodi noto‘g‘ri (${plate.length >= 2 ? plate.substring(0, 2) : plate})';
  }
  if (!_personPlate.hasMatch(plate) && !_companyPlate.hasMatch(plate)) {
    return 'Format: 01 A 123 BC yoki 01 123 ABC';
  }
  return null;
}

/// "01A123BC" → "01 A 123 BC", "01123ABC" → "01 123 ABC" (ko'rsatish uchun).
/// Raqamsiz → "Raqamsiz", tranzit → "Tranzit · T123456".
String formatUzPlate(String raw) {
  final p = normalizePlate(raw);
  if (isNoPlate(p)) return 'Raqamsiz';
  if (p.startsWith(transitPrefix)) {
    final rest = raw.trim().substring(raw.trim().toUpperCase().indexOf(transitPrefix) + transitPrefix.length).trim();
    return rest.isEmpty ? 'Tranzit' : 'Tranzit · $rest';
  }
  if (_personPlate.hasMatch(p)) return '${p.substring(0, 2)} ${p[2]} ${p.substring(3, 6)} ${p.substring(6)}';
  if (_companyPlate.hasMatch(p)) return '${p.substring(0, 2)} ${p.substring(2, 5)} ${p.substring(5)}';
  return raw;
}
