import 'package:avtosavdo/features/cars/data/models/car_dto.dart';
import 'package:avtosavdo/features/cars/domain/entities/car.dart';
import 'package:avtosavdo/features/cars/domain/logic/car_validation.dart';
import 'package:flutter_test/flutter_test.dart';

/// Server omborda bir xil raqamli ikkita mashinaga ruxsat bermaydi (409 CAR_ALREADY_IN_STOCK).
/// Shuning uchun har bir raqamsiz mashina serverga noyob qiymat bilan yuboriladi.
Car _car({int? id, required String plate}) =>
    Car(id: id, model: 'Cobalt', year: 2024, plate: plate, price: 0, createdAt: DateTime(2026, 10, 19));

void main() {
  test('yangi raqamsiz mashina: har safar noyob qiymat, ilovada "Raqamsiz" ko‘rinadi', () async {
    final a = newNoPlateValue();
    await Future<void>.delayed(const Duration(milliseconds: 2));
    final b = newNoPlateValue();
    expect(a, isNot(b));
    expect(a, matches(RegExp(r'^RAQAMSIZ[0-9A-Z]{6}$')));
    expect(formatUzPlate(a), 'Raqamsiz');
    expect(isSpecialPlate(a), isTrue);
    expect(isNoPlate('Raqamsiz'), isTrue);
  });

  test('ikkita raqamsiz mashina ilova tekshiruvidan o‘tadi', () {
    final first = _car(id: 1, plate: 'Raqamsiz');
    final second = _car(plate: newNoPlateValue());
    expect(validateCar(second, others: [first]).containsKey(CarField.plate), isFalse);
  });

  test('serverga: yangi mashina — noyob raqam, tahrirda raqamsiz qolsa — raqam yuborilmaydi', () {
    final created = CarRequestDto.fromEntity(_car(plate: noPlateValue)).toJson();
    expect(created['plate'], matches(RegExp(r'^RAQAMSIZ[0-9A-Z]{6}$')));

    final edited = CarRequestDto.fromEntity(_car(id: 5, plate: noPlateValue)).toJson();
    expect(edited.containsKey('plate'), isFalse);

    final unique = CarRequestDto.fromEntity(_car(id: 5, plate: 'RAQAMSIZK9X2QA')).toJson();
    expect(unique['plate'], 'RAQAMSIZK9X2QA');

    final real = CarRequestDto.fromEntity(_car(plate: '01 A 123 BC')).toJson();
    expect(real['plate'], '01A123BC');
  });
}
