import '../entities/car_expense.dart';

/// Mashina xarajatlari (olingan narx ham shu yerda — "Mashina olingan narxi" yozuvi).
abstract interface class CarExpensesRepository {
  /// Xarajat qo'shilganda yoki o'chirilganda signal beradi.
  Stream<void> get changes;

  /// Mashina xarajatlari. [refresh] — xotiradagi nusxa emas, serverdan qayta.
  Future<List<CarExpense>> getExpenses(int carId, {bool refresh = false});

  Future<void> addExpense({required int carId, required DateTime date, required String title, required int amount});

  Future<void> deleteExpense(CarExpense expense);
}
