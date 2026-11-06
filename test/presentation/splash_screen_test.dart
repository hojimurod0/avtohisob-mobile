import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avtosavdo/core/theme/app_theme.dart';
import 'package:avtosavdo/features/auth/presentation/screens/splash_screen.dart';

void main() {
  testWidgets('SplashScreen shows brand and calls onDone after animation', (tester) async {
    var done = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: SplashScreen(onDone: () => done = true),
      ),
    );

    await tester.pump(const Duration(milliseconds: 1200));
    expect(find.text('AvtoSavdo'), findsOneWidget);
    expect(done, isFalse);

    await tester.pump(SplashScreen.duration);
    expect(done, isTrue);
  });
}
