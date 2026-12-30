import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_sched_ai/app/app.dart';
import 'package:smart_sched_ai/core/database/app_database.dart';
import 'package:smart_sched_ai/features/scheduling/presentation/providers/app_providers.dart';

void main() {
  testWidgets('SmartSchedApp renders dashboard shell cleanly', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = await tester.runAsync(
      () => AppDatabase.openForTesting(seedSampleData: true),
    );
    expect(db, isNotNull);
    addTearDown(() async {
      await tester.runAsync(db!.close);
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db!)],
        child: const SmartSchedApp(),
      ),
    );

    // Allow microtask loadAll() SQLite FFI queries to complete outside FakeAsync.
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();

    expect(find.text('SmartSched AI'), findsWidgets);
    expect(find.text('SmartSched AI Dashboard'), findsOneWidget);
    expect(find.text('Faculty Members'), findsOneWidget);
    expect(find.text('Generate Timetable'), findsOneWidget);
    expect(find.text('9'), findsOneWidget); // 9 seeded teachers
  });

  testWidgets('SmartSchedApp renders mobile layout cleanly', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = await tester.runAsync(
      () => AppDatabase.openForTesting(seedSampleData: true),
    );
    expect(db, isNotNull);
    addTearDown(() async {
      await tester.runAsync(db!.close);
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db!)],
        child: const SmartSchedApp(),
      ),
    );

    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();

    expect(find.text('SmartSched AI Dashboard'), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
  });
}
