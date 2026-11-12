import 'package:avtohisob/features/cars/domain/entities/car.dart';
import 'package:avtohisob/features/clients/domain/logic/client_filters.dart';
import 'package:avtohisob/features/sales/domain/entities/sale.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final car = Car(id: 1, model: 'Chevrolet Cobalt', year: 2024, plate: '01 A 123 BC', price: 14000, createdAt: DateTime(2026));
  final sale = Sale(
    id: 10,
    carId: 1,
    buyerName: 'Azizbek Karimov',
    buyerPhone: '+998 90 123 45 67',
    passportNumber: 'AD1234567',
    passportPinfl: '31234567890124',
    type: SaleType.plan,
    saleDate: DateTime(2026, 10, 1),
    price: 14000,
    downPayment: 4000,
    createdAt: DateTime(2026, 10, 1),
  );

  test('matchesClientQuery matches name, phone digits, pinfl, passport, car model, and plate', () {
    expect(matchesClientQuery(query: '', sale: sale, car: car), isTrue);
    expect(matchesClientQuery(query: 'aziz', sale: sale, car: car), isTrue);
    expect(matchesClientQuery(query: '1234567', sale: sale, car: car), isTrue);
    expect(matchesClientQuery(query: '312345', sale: sale, car: car), isTrue);
    expect(matchesClientQuery(query: 'AD123', sale: sale, car: car), isTrue);
    expect(matchesClientQuery(query: 'cobalt', sale: sale, car: car), isTrue);
    expect(matchesClientQuery(query: '01a123', sale: sale, car: car), isTrue);
    expect(matchesClientQuery(query: 'malibu', sale: sale, car: car), isFalse);
  });

  test('matchesQuickPaymentQuery supports multi-word and type tokens', () {
    expect(matchesQuickPaymentQuery(query: 'aziz cobalt', sale: sale, car: car), isTrue);
    expect(matchesQuickPaymentQuery(query: 'nasiya 2024', sale: sale, car: car), isTrue);
    expect(matchesQuickPaymentQuery(query: 'naqd', sale: sale, car: car), isFalse);
    expect(matchesQuickPaymentQuery(query: '9012345', sale: sale, car: car), isTrue);
  });
}

