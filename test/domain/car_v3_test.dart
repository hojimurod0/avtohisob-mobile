// v3 (2026-12-02): mashina kartasidagi tannarx/foyda maydonlari, kim olgan/kim sotgan va 10 ta faol xodim limiti.
import 'package:avtohisob/features/cars/data/models/car_dto.dart';
import 'package:avtohisob/features/cars/domain/entities/car.dart';
import 'package:avtohisob/features/costs/domain/entities/car_expense.dart';
import 'package:avtohisob/features/costs/domain/logic/costs.dart';
import 'package:avtohisob/features/staff/domain/entities/staff_member.dart';
import 'package:avtohisob/features/staff/presentation/bloc/staff_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _json({Map<String, dynamic> extra = const {}}) => {
  'id': 7,
  'model': 'Cobalt',
  'year': 2022,
  'plate': '01A123BC',
  'price': 12000,
  'status': 'sold',
  'note': '',
  ...extra,
};

Car _car({int? costTotal, int purchase = 0, int? total, CarStatus status = CarStatus.sold}) => Car(
  id: 1,
  model: 'Cobalt',
  price: 12000,
  status: status,
  purchasePrice: purchase,
  totalExpenses: total,
  costTotal: costTotal,
  createdAt: DateTime(2026, 1, 1),
);

StaffMember _member(int i, {bool active = true}) => StaffMember(id: '$i', name: 'Xodim $i', phone: '+99890000000$i', isActive: active);

void main() {
  group('CarDto v3', () {
    test('created_by, sale.sold_by, purchase_price, expenses_total, cost_total, profit o‘qiladi', () {
      final car = CarDto.fromJson(
        _json(
          extra: {
            'created_by': {'id': 's1', 'name': ' Sardor '},
            'purchase_price': 10000,
            'expenses_total': 450,
            'cost_total': 10450,
            'total_expenses': 10450,
            'profit': 1550,
            'sale': {
              'id': 3,
              'type': 'plan',
              'price': 12000,
              'status': 'active',
              'sold_by': {'id': 'o1', 'name': 'Egasi'},
            },
          },
        ),
      ).toEntity();
      expect(car.createdByName, 'Sardor');
      expect(car.soldByName, 'Egasi');
      expect(car.purchasePrice, 10000);
      expect(car.expensesTotal, 450);
      expect(car.costTotal, 10450);
      expect(car.totalExpenses, 10450);
      expect(car.profit, 1550);
    });

    test('eski server / eski yozuv: maydonlar yo‘q yoki null — bo‘sh, xato yo‘q', () {
      final old = CarDto.fromJson(_json()).toEntity();
      expect(old.createdByName, '');
      expect(old.soldByName, '');
      expect(old.costTotal, isNull);
      expect(old.profit, isNull);
      final legacy = CarDto.fromJson(
        _json(extra: {'created_by': null, 'profit': null, 'sale': {'id': 3, 'sold_by': null}}),
      ).toEntity();
      expect(legacy.createdByName, '');
      expect(legacy.soldByName, '');
      expect(legacy.profit, isNull);
    });
  });

  group('Tannarx: cost_total (ikki marta hisoblanmaydi)', () {
    test('misol: 10 000 + 300 + 100 + 50 = 10 450; 12 000 ga sotilsa foyda 1 550', () {
      // `total_expenses` olingan narxni o'z ichiga oladi — purchase + total_expenses = 20 450 bo'lib qolmasligi kerak.
      final cost = carCostOf(car: _car(costTotal: 10450, purchase: 10000, total: 10450));
      expect(cost.loaded, isTrue);
      expect(cost.purchase, 10000);
      expect(cost.extra, 450);
      expect(cost.total, 10450);
      expect(cost.profitAt(12000), 1550);
    });

    test('olingan narxi kiritilmagan: foyda hisoblanmaydi', () {
      final cost = carCostOf(car: _car(costTotal: 450, purchase: 0, total: 450));
      expect(cost.loaded, isTrue);
      expect(cost.known, isFalse);
      expect(cost.profitAt(12000), isNull);
    });

    test('yuklangan ro‘yxat serverdagi xulosadan ustun', () {
      final list = [
        CarExpense(id: 'a', carId: 1, date: DateTime(2026), title: purchaseExpenseTitle, amount: 9000),
        CarExpense(id: 'b', carId: 1, date: DateTime(2026), title: 'Ta’mir', amount: 200),
      ];
      final cost = carCostOf(car: _car(costTotal: 10450, purchase: 10000), expenses: list);
      expect(cost.total, 9200);
    });

    test('v3 serverda foyda hisobi uchun xarajatlar so‘ralmaydi', () {
      expect(needsExpenses(_car(costTotal: 10450, total: 10450)), isFalse);
      expect(needsExpenses(_car(costTotal: 0, total: 0)), isFalse);
      // Eski server: avvalgi qoida.
      expect(needsExpenses(_car(total: 300)), isTrue);
      expect(needsExpenses(_car(total: 0)), isFalse);
    });
  });

  group('Xodimlar soni', () {
    test('faol soni bloklanganlarsiz sanaladi (cheklov yo‘q)', () {
      final st = StaffState(members: [for (var i = 0; i < 15; i++) _member(i), _member(20, active: false)]);
      expect(st.activeCount, 15);
    });
  });
}
