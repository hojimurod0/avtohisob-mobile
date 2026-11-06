import 'package:json_annotation/json_annotation.dart';

import '../../../../core/network/json_parsers.dart';
import '../../../../core/utils/dates.dart';
import '../../domain/entities/car_expense.dart';

part 'expense_dto.g.dart';

/// `GET /cars/:id/expenses` javobidagi xarajat.
@JsonSerializable(fieldRename: FieldRename.snake, createToJson: false)
class ExpenseDto {
  const ExpenseDto({required this.id, this.date, required this.title, required this.amount});

  /// Serverdagi identifikator o'zgarishsiz saqlanadi (`DELETE /expenses/:id`).
  @JsonKey(fromJson: strFrom)
  final String id;
  @JsonKey(fromJson: dateOrNull)
  final DateTime? date;
  @JsonKey(fromJson: strFrom)
  final String title;
  @JsonKey(fromJson: intFrom)
  final int amount;

  factory ExpenseDto.fromJson(Map<String, dynamic> json) => _$ExpenseDtoFromJson(json);

  CarExpense toEntity(int carId) => CarExpense(id: id, carId: carId, date: date ?? today(), title: title.trim(), amount: amount);
}

/// `POST /cars/:id/expenses` so'rov tanasi.
@JsonSerializable(fieldRename: FieldRename.snake, createFactory: false)
class ExpenseRequestDto {
  const ExpenseRequestDto({required this.date, required this.title, required this.amount});

  /// "2026-11-06"
  final String date;
  final String title;
  final int amount;

  Map<String, dynamic> toJson() => _$ExpenseRequestDtoToJson(this);
}
