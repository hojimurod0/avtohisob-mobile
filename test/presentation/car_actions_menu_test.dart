import 'package:avtohisob/core/theme/app_theme.dart';
import 'package:avtohisob/features/cars/presentation/widgets/car_actions_menu.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrap(Widget child) => MaterialApp(theme: AppTheme.light(), home: Scaffold(body: Center(child: child)));

void main() {
  testWidgets('U1: ro‘yxat kartasida "Sotish" birinchi band va bosilganda sotish boshlanadi', (tester) async {
    var sold = 0;
    await tester.pumpWidget(_wrap(CarActionsMenu(onEdit: () {}, onDelete: () {}, onSell: () => sold++)));
    await tester.tap(find.byTooltip('Amallar'));
    await tester.pumpAndSettle();
    final labels = tester.widgetList<Text>(find.descendant(of: find.byType(PopupMenuItem<VoidCallback>), matching: find.byType(Text)));
    expect(labels.map((t) => t.data), ['Sotish', 'Tahrirlash', 'O‘chirish']);
    await tester.tap(find.text('Sotish'));
    await tester.pumpAndSettle();
    expect(sold, 1);
  });

  testWidgets('onSell berilmasa (sotilgan mashina, mashina sahifasi) — "Sotish" yo‘q', (tester) async {
    await tester.pumpWidget(_wrap(CarActionsMenu(onEdit: () {}, onDelete: () {})));
    await tester.tap(find.byTooltip('Amallar'));
    await tester.pumpAndSettle();
    expect(find.text('Sotish'), findsNothing);
    expect(find.text('Tahrirlash'), findsOneWidget);
  });
}
