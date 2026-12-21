// Smoke test for the first screen. This file also stops `flutter create .`
// from adding its counter-app sample test, which would not compile here.

import 'package:finsight/data/repository.dart';
import 'package:finsight/ingestion/normalizer.dart';
import 'package:finsight/ingestion/pipeline.dart';
import 'package:finsight/ingestion/sms_parser.dart';
import 'package:finsight/main.dart';
import 'package:finsight/state/app_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support.dart';

void main() {
  late AppState state;

  setUp(() async {
    final rules = loadRules();
    final repo = Repository(await openTestDb());
    state = AppState(
      repo: repo,
      pipeline: IngestionPipeline(repo, SmsParser(rules.hints), Normalizer(rules, 'test')),
      rules: rules,
    );
  });

  testWidgets('a new install shows FinSight and asks for a name before consent', (tester) async {
    await tester.pumpWidget(ChangeNotifierProvider.value(value: state, child: const FinSightApp()));
    expect(find.text('FinSight'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('What should we call you?'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pump();
    expect(find.text('Enter your name'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), '  Sharan  ');
    await tester.runAsync(() async {
      await tester.tap(find.text('Continue'));
      expect(await state.repo.setting('user_name'), 'Sharan');
    });
    await tester.pumpAndSettle();
    expect(find.text('The message text never leaves your phone'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Allow reading bank SMS'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Try with demo data instead'), findsOneWidget);
  });

  testWidgets('returning users open the dashboard after the launch animation', (tester) async {
    await tester.runAsync(() async {
      await state.repo.setSetting('consent_ts', '2026-12-04');
      await state.repo.setSetting('user_name', 'Sharan');
      await state.load();
    });
    await tester.pumpWidget(ChangeNotifierProvider.value(value: state, child: const FinSightApp()));
    expect(find.text('FinSight'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('Hi, Sharan'), findsOneWidget);
    expect(find.text('Safe to spend'), findsOneWidget);
    expect(find.text('Process a transaction'), findsOneWidget);
    expect(find.text('This month'), findsNothing);
    expect(find.text('What should we call you?'), findsNothing);
  });

  testWidgets('wide dashboard links to forecast and subscription cards', (tester) async {
    tester.view.physicalSize = const Size(1250, 950);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.runAsync(() async {
      await state.repo.setSetting('consent_ts', '2026-12-04');
      await state.repo.setSetting('user_name', 'Rohith');
      await state.load();
    });
    state.manualBalancePaise = 1208300;
    state.savingsTargetPaise = 300000;
    state.insights = {
      'as_of': DateTime.now().toIso8601String().substring(0, 10),
      'forecast': {'spent_so_far_paise': 716700, 'projected_month_end_paise': 3070000,
          'recurring_due_paise': 700000},
      'recurring': {'items': [
        {'merchant_norm': 'Netflix', 'kind': 'subscription', 'category': 'subscriptions',
          'confidence': .95, 'period': 'monthly', 'occurrences': 3, 'median_amount_paise': 64900,
          'monthly_cost_paise': 64900, 'yearly_cost_paise': 778800, 'next_due': '2027-01-15'},
      ]},
      'anomalies': {'items': [
        {'id': '1', 'amount_paise': 485000, 'category': 'food', 'reason': 'Above the usual range.'},
      ]},
    };
    await tester.pumpWidget(ChangeNotifierProvider.value(value: state, child: const FinSightApp()));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.text('₹2,083'), findsOneWidget);
    await tester.tap(find.text('View insights'));
    await tester.pumpAndSettle();
    expect(find.text('Month-end forecast'), findsOneWidget);
    expect(find.text('Unusual spending'), findsOneWidget);
    await tester.tap(find.text('Review subscription'));
    await tester.pumpAndSettle();
    expect(find.text('Netflix'), findsOneWidget);
    expect(find.textContaining('₹7,788'), findsOneWidget);
  });

}
