// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'expense_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ExpenseDto _$ExpenseDtoFromJson(Map<String, dynamic> json) => ExpenseDto(
  id: strFrom(json['id']),
  date: dateOrNull(json['date']),
  title: strFrom(json['title']),
  amount: intFrom(json['amount']),
);

Map<String, dynamic> _$ExpenseRequestDtoToJson(ExpenseRequestDto instance) =>
    <String, dynamic>{
      'date': instance.date,
      'title': instance.title,
      'amount': instance.amount,
    };
