import 'package:avtohisob/core/theme/app_theme.dart';
import 'package:avtohisob/features/sales/domain/entities/payment.dart';
import 'package:avtohisob/features/sales/presentation/widgets/payment_receipt_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pump(WidgetTester tester, {int? saleId}) => tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(
        body: PaymentReceiptDialog(
          receiptNumber: 'KVT-000012',
          buyerName: 'Sardor Karimov',
          buyerPhone: '',
          carModel: 'Gentra',
          carPlate: '01 D 456 CC',
          amount: 3000,
          currency: 'USD',
          date: DateTime(2026, 11, 1),
          method: PaymentMethod.card,
          remainingAfter: 7000,
          saleId: saleId,
        ),
      ),
    ),
  );

  testWidgets('to‘lov chekida saytdagi hisobot havolasi bor', (tester) async {
    await pump(tester, saleId: 5);
    expect(find.text('Hisobotni saytda ko‘rish'), findsOneWidget);
  });

  testWidgets('sotuv id si bo‘lmasa havola chiqmaydi', (tester) async {
    await pump(tester);
    expect(find.text('Hisobotni saytda ko‘rish'), findsNothing);
  });
}
