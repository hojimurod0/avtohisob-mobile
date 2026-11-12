import 'package:avtohisob/core/network/offline_cache.dart';
import 'package:avtohisob/features/cars/domain/entities/car.dart';
import 'package:avtohisob/features/cars/domain/logic/car_validation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Raqamsiz va tranzit mashina: format tekshirilmaydi, chiroyli ko‘rinadi', () {
    final base = Car(model: 'Cobalt', year: 2025, price: 0, plate: noPlateValue, createdAt: DateTime(2026));
    expect(validateCar(base), isEmpty);
    expect(validateCar(Car(model: 'Cobalt', year: 2025, price: 0, plate: 'TRANZIT T123456', createdAt: DateTime(2026))), isEmpty);
    expect(
      validateCar(Car(model: 'Cobalt', year: 2025, price: 0, plate: '02 A 123 BC', createdAt: DateTime(2026))).containsKey(CarField.plate),
      isTrue,
    );
    expect(isSpecialPlate('Raqamsiz'), isTrue);
    expect(formatUzPlate(noPlateValue), 'Raqamsiz');
    expect(formatUzPlate('TRANZIT T123456'), 'Tranzit · T123456');
    expect(formatUzPlate('01A123BC'), '01 A 123 BC');
  });

  test('OfflineCache: saqlangan ro‘yxat internet yo‘qda qaytadi', () async {
    await OfflineCache.clear();
    expect(await OfflineCache.load('/cars'), isNull);
    await OfflineCache.save('/cars', [
      {'id': 'c1', 'model': 'Kia'},
    ]);
    expect(OfflineCache.offlineSince.value, isNull);
    final cached = await OfflineCache.load('/cars');
    expect(cached!.single['model'], 'Kia');
    expect(OfflineCache.offlineSince.value, isNotNull);
    await OfflineCache.clear();
    expect(OfflineCache.offlineSince.value, isNull);
  });
}
