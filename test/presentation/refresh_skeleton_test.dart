import 'package:avtosavdo/app/app_refresh.dart';
import 'package:avtosavdo/core/theme/app_theme.dart';
import 'package:avtosavdo/core/widgets/shimmer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('yangilanayotganda faqat shu qism shimmer bo‘ladi, tugagach mazmun qaytadi', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const Scaffold(
          body: Column(
            children: [
              Text('Sarlavha'),
              RefreshSkeleton(skeleton: SkeletonTile(), child: Text('Ro‘yxat')),
            ],
          ),
        ),
      ),
    );
    expect(find.text('Ro‘yxat'), findsOneWidget);
    expect(find.byType(Shimmer), findsNothing);

    appRefreshing.value = true;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(Shimmer), findsOneWidget);
    expect(find.text('Sarlavha'), findsOneWidget);
    expect(find.text('Ro‘yxat'), findsNothing);

    appRefreshing.value = false;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Ro‘yxat'), findsOneWidget);
    expect(find.byType(Shimmer), findsNothing);
  });

  testWidgets('birinchi yuklanishda (ma’lumot hali yo‘q) shimmer ko‘rinadi', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const Scaffold(
          body: RefreshSkeleton(loading: true, skeleton: SkeletonTile(), child: Text('Ro‘yxat')),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(Shimmer), findsOneWidget);
  });
}
