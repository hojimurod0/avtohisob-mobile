import 'package:avtosavdo/core/events/data_changes.dart';
import 'package:avtosavdo/core/network/api_endpoints.dart';
import 'package:avtosavdo/core/network/api_exceptions.dart';
import 'package:avtosavdo/core/network/json_parsers.dart';
import 'package:avtosavdo/features/cars/data/models/car_dto.dart';
import 'package:avtosavdo/features/costs/data/datasources/expenses_remote_data_source.dart';
import 'package:avtosavdo/features/costs/data/models/expense_dto.dart';
import 'package:avtosavdo/features/costs/data/repositories/local_overheads_repository.dart';
import 'package:avtosavdo/features/costs/data/repositories/remote_car_expenses_repository.dart';
import 'package:avtosavdo/features/costs/domain/entities/overhead.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeRemote implements ExpensesRemoteDataSource {
  final added = <(int, Map<String, dynamic>)>[];
  final deleted = <String>[];
  int gets = 0;

  @override
  Future<List<ExpenseDto>> getExpenses(int carId) async {
    gets++;
    return [
      ExpenseDto.fromJson({'id': 'e-uuid-1', 'date': '2026-10-01', 'title': 'Mashina olingan narxi', 'amount': '8000'}),
      ExpenseDto.fromJson({'id': 'e-uuid-2', 'date': '2026-10-05T00:00:00.000Z', 'title': ' Ta’mir ', 'amount': 300}),
    ];
  }

  @override
  Future<void> addExpense(int carId, ExpenseRequestDto request) async => added.add((carId, request.toJson()));

  @override
  Future<void> deleteExpense(String id) async {
    deleted.add(id);
    throw const NotFoundException();
  }
}

void main() {
  test('xarajat yo‘llari: mashina UUID si va xarajat ID si serverdagidek', () {
    final carId = IdRegistry.toInt('8f1c2d3e-aaaa-bbbb-cccc-123456789abc');
    expect(ApiEndpoints.carExpenses(carId), '/cars/8f1c2d3e-aaaa-bbbb-cccc-123456789abc/expenses');
    expect(ApiEndpoints.expense('e-uuid-1'), '/expenses/e-uuid-1');
  });

  test('mashina: purchase_price va total_expenses o‘qiladi (yo‘q bo‘lsa — noma’lum)', () {
    final car = CarDto.fromJson({'id': 5, 'model': 'Cobalt', 'plate': '01A123BC', 'price': 9500, 'status': 'stock', 'note': ''});
    expect(car.toEntity().totalExpenses, isNull);
    final withCost = CarDto.fromJson({
      'id': 5,
      'model': 'Cobalt',
      'plate': '01A123BC',
      'price': 9500,
      'status': 'stock',
      'note': '',
      'purchase_price': '7000',
      'total_expenses': 8300,
    }).toEntity();
    expect(withCost.purchasePrice, 7000);
    expect(withCost.totalExpenses, 8300);
  });

  test('masofaviy xarajatlar: o‘qish, xotirada saqlash, qo‘shish va o‘chirish', () async {
    final remote = _FakeRemote();
    final changes = DataChanges();
    var notified = 0;
    changes.stream.listen((_) => notified++);
    final repo = RemoteCarExpensesRepository(remote: remote, changes: changes);

    final list = await repo.getExpenses(7);
    expect(list.map((e) => e.title), ['Ta’mir', 'Mashina olingan narxi'], reason: 'yangisi birinchi, bo‘shliqsiz');
    expect(list.last.isPurchase, isTrue);
    expect(list.first.date, DateTime(2026, 10, 5));
    await repo.getExpenses(7);
    expect(remote.gets, 1, reason: 'ikkinchi marta xotiradan');

    await repo.addExpense(carId: 7, date: DateTime(2026, 11, 2), title: 'Yuvish', amount: 20);
    expect(remote.added.single.$1, 7);
    expect(remote.added.single.$2, {'date': '2026-11-02', 'title': 'Yuvish', 'amount': 20});
    await repo.getExpenses(7);
    expect(remote.gets, 2, reason: 'yozuvdan keyin qayta so‘raladi');

    await repo.deleteExpense(list.first); // serverda yo'q (404) — o'chirilgan hisoblanadi
    expect(remote.deleted, ['e-uuid-2']);
    await Future<void>.delayed(Duration.zero);
    expect(notified, 2);
  });

  test('umumiy xarajatlar: telefonda, har hisob uchun alohida saqlanadi', () async {
    SharedPreferences.setMockInitialValues({});
    var owner = '11';
    final repo = LocalOverheadsRepository(owner: () async => owner);

    await repo.addOverhead(Overhead(id: '', date: DateTime(2026, 10, 5), category: 'Ijara', note: 'Oktabr', amount: 200));
    await repo.addOverhead(Overhead(id: '', date: DateTime(2026, 11, 5), category: 'Reklama', amount: 50));
    final list = await repo.getOverheads();
    expect(list.map((o) => o.category), ['Reklama', 'Ijara']);
    expect(list.last.note, 'Oktabr');
    expect(list.map((o) => o.id).toSet().length, 2);

    // Qayta ochilganda ham saqlangan.
    expect((await LocalOverheadsRepository(owner: () async => '11').getOverheads()).length, 2);

    owner = '22';
    expect(await repo.getOverheads(), isEmpty, reason: 'boshqa avtosalon hisobi');

    owner = '';
    expect((await repo.getOverheads()), isEmpty, reason: 'egasi noma’lum — oxirgi ma’lum hisob (22)');

    owner = '11';
    await repo.deleteOverhead(list.first.id);
    expect((await repo.getOverheads()).single.category, 'Ijara');
  });
}
