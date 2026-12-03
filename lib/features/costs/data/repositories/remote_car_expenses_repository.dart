import '../../../../core/events/data_changes.dart';
import '../../../../core/network/api_exceptions.dart';
import '../../../../core/network/api_guard.dart';
import '../../../../core/network/json_parsers.dart';
import '../../domain/entities/car_expense.dart';
import '../../domain/repositories/costs_repositories.dart';
import '../datasources/expenses_remote_data_source.dart';
import '../models/expense_dto.dart';

/// Mashina xarajatlari — backend API orqali (`/cars/:id/expenses`, `/expenses/:id`).
///
/// Yuklangan ro'yxat xotirada saqlanadi: foyda sahifasi va mashina sahifasi bir xil ro'yxatni qayta so'ramaydi.
/// Yozuvdan keyin [DataChanges] xabar beradi — ombor ro'yxati (mashinadagi `total_expenses`) ham yangilanadi.
class RemoteCarExpensesRepository implements CarExpensesRepository {
  RemoteCarExpensesRepository({required ExpensesRemoteDataSource remote, required DataChanges changes})
    : _remote = remote,
      _changes = changes;

  final ExpensesRemoteDataSource _remote;
  final DataChanges _changes;
  final Map<int, List<CarExpense>> _cache = {};

  @override
  Stream<void> get changes => _changes.stream;

  @override
  Future<List<CarExpense>> getExpenses(int carId, {bool refresh = false}) async {
    final cached = _cache[carId];
    if (!refresh && cached != null) return cached;
    try {
      return await guardApi(() async {
        final list = (await _remote.getExpenses(carId)).map((d) => d.toEntity(carId)).toList()..sort((a, b) => b.date.compareTo(a.date));
        return _cache[carId] = List.unmodifiable(list);
      });
    } catch (_) {
      // Internet yo'q — oxirgi yuklangan ro'yxat (bo'lsa).
      if (cached != null) return cached;
      rethrow;
    }
  }

  @override
  Future<void> addExpense({required int carId, required DateTime date, required String title, required int amount}) => guardApi(() async {
    await _remote.addExpense(carId, ExpenseRequestDto(date: apiDate(date), title: title, amount: amount));
    _cache.remove(carId);
    _changes.notify(DataChange.car(carId));
  });

  @override
  Future<void> deleteExpense(CarExpense expense) => guardApi(() async {
    try {
      await _remote.deleteExpense(expense.id);
    } on NotFoundException catch (_) {
      // Serverda allaqachon yo'q — o'chirilgan hisoblanadi.
    }
    _cache.remove(expense.carId);
    _changes.notify(DataChange.car(expense.carId));
  });
}
