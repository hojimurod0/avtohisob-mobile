import 'package:avtohisob/core/theme/app_theme.dart';
import 'package:avtohisob/core/widgets/kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pump(WidgetTester tester, {required bool busy, required VoidCallback onPressed, bool still = false}) => tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: still),
          child: Scaffold(
            body: BigButton(label: 'Omborga qo‘shish', busy: busy, busyLabel: 'Omborga qo‘shilmoqda', onPressed: onPressed),
          ),
        ),
      ),
    ),
  );

  String shownText(WidgetTester tester) => tester.widget<RichText>(find.byType(RichText).first).text.toPlainText();

  testWidgets('band bo‘lsa "qo‘shilmoqda" yozuvi chiqadi va tugma bosilmaydi', (tester) async {
    var taps = 0;
    await pump(tester, busy: true, onPressed: () => taps++);
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Omborga qo‘shish'), findsNothing);
    expect(shownText(tester), startsWith('Omborga qo‘shilmoqda'));

    await tester.tap(find.byType(FilledButton));
    expect(taps, 0);
  });

  testWidgets('nuqtalar yuguradi: matn uzunligi o‘zgarmaydi (joy oldindan ajratilgan)', (tester) async {
    await pump(tester, busy: true, onPressed: () {});
    await tester.pump(const Duration(milliseconds: 50));
    final first = shownText(tester);
    await tester.pump(const Duration(milliseconds: 600));
    expect(shownText(tester).length, first.length);
    expect(shownText(tester), endsWith('...'));
  });

  testWidgets('animatsiya o‘chirilgan bo‘lsa — harakatsiz "..."', (tester) async {
    await pump(tester, busy: true, onPressed: () {}, still: true);
    expect(shownText(tester), 'Omborga qo‘shilmoqda...');
  });

  testWidgets('band bo‘lmasa oddiy tugma bosiladi', (tester) async {
    var taps = 0;
    await pump(tester, busy: false, onPressed: () => taps++);
    expect(find.text('Omborga qo‘shish'), findsOneWidget);
    await tester.tap(find.byType(FilledButton));
    expect(taps, 1);
  });
}
