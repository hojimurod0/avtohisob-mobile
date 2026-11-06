import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_endpoints.dart';
import '../models/expense_dto.dart';

abstract interface class ExpensesRemoteDataSource {
  Future<List<ExpenseDto>> getExpenses(int carId);

  Future<void> addExpense(int carId, ExpenseRequestDto request);

  Future<void> deleteExpense(String id);
}

class ExpensesRemoteDataSourceImpl implements ExpensesRemoteDataSource {
  const ExpensesRemoteDataSourceImpl(this._client);

  final ApiClient _client;

  @override
  Future<List<ExpenseDto>> getExpenses(int carId) async =>
      ApiClient.extractList(await _client.get(ApiEndpoints.carExpenses(carId))).map(ExpenseDto.fromJson).toList();

  @override
  Future<void> addExpense(int carId, ExpenseRequestDto request) => _client.post(ApiEndpoints.carExpenses(carId), body: request.toJson());

  @override
  Future<void> deleteExpense(String id) => _client.delete(ApiEndpoints.expense(id));
}
