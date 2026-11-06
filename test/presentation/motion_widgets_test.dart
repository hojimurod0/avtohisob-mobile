import 'package:avtosavdo/core/theme/app_theme.dart';
import 'package:avtosavdo/core/widgets/kit.dart';
import 'package:avtosavdo/core/widgets/motion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget app(Widget child, {bool still = false}) => MaterialApp(
    theme: AppTheme.light(),
    home: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: still),
        child: Scaffold(body: Center(child: child)),
      ),
    ),
  );

  double badgeScale(WidgetTester tester) => tester.widget<ScaleTransition>(find.descendant(of: find.byType(SuccessBadge), matching: find.byType(ScaleTransition))).scale.value;

  testWidgets('muvaffaqiyat nishoni: kattalashib chiqadi va oxirida to‘liq ko‘rinadi', (tester) async {
    await tester.pumpWidget(app(const SuccessBadge(size: 64, color: Colors.green, iconColor: Colors.white)));
    expect(badgeScale(tester), lessThan(1));
    await tester.pumpAndSettle();
    expect(badgeScale(tester), 1);
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
  });

  testWidgets('animatsiya o‘chirilgan bo‘lsa — nishon darhol to‘liq', (tester) async {
    await tester.pumpWidget(app(const SuccessBadge(size: 64, color: Colors.green, iconColor: Colors.white), still: true));
    await tester.pump();
    expect(badgeScale(tester), 1);
  });

  testWidgets('maydonda xato paydo bo‘lsa silkinadi, keyin joyiga qaytadi', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    Widget field(String? error) => app(SizedBox(width: 300, child: LabeledField(label: 'Ism', controller: controller, errorText: error)));
    Offset pos() => tester.getTopLeft(find.byType(TextField));

    await tester.pumpWidget(field(null));
    final start = pos();
    await tester.pumpWidget(field('Ismni kiriting'));
    await tester.pump(const Duration(milliseconds: 40));
    expect(pos().dx, isNot(start.dx));
    await tester.pumpAndSettle();
    expect(pos().dx, start.dx);
  });
}
