import 'package:finsight/api/api_client.dart';
import 'package:finsight/data/repository.dart';
import 'package:finsight/ingestion/normalizer.dart';
import 'package:finsight/ingestion/pipeline.dart';
import 'package:finsight/ingestion/sms_parser.dart';
import 'package:finsight/state/app_state.dart';
import 'package:finsight/ui/overview_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'api_client_test.dart' show sample;
import 'support.dart';

class ScenarioState extends AppState {
  ScenarioState({
    required super.repo,
    required super.pipeline,
    required super.rules,
  });

  List<Map<String, Object?>>? submitted;

  @override
  Future<Map<String, dynamic>> simulateSpending(
    List<Map<String, Object?>> changes,
  ) async {
    submitted = changes;
    return {
      'baseline': {
        'projected_month_end_paise': 500000,
        'safe_daily_paise': null,
      },
      'scenario': {
        'projected_month_end_paise': 400000,
        'safe_daily_paise': null,
      },
      'saving_this_month_paise': 100000,
      'saving_per_month_paise': 125000,
      'notes': ['Estimated from recent spending.'],
    };
  }
}

void main() {
  late ScenarioState state;

  setUp(() async {
    final rules = loadRules();
    final repo = Repository(await openTestDb());
    state = ScenarioState(
      repo: repo,
      pipeline: IngestionPipeline(
        repo,
        SmsParser(rules.hints),
        Normalizer(rules, 'test'),
      ),
      rules: rules,
    );
    addTearDown(repo.db.close);
    addTearDown(state.dispose);
    await state.load();
    state.server = const ServerConfig(
      baseUrl: 'https://laptop',
      token: 'token',
      fingerprint: 'ab',
    );
    state.transactions = [sample()];
    state.insights = {
      'recurring': {
        'items': [
          {'merchant_norm': 'netflix'},
        ],
      },
    };
  });

  testWidgets(
    'compares a category cut and recurring cancellation from Overview',
    (tester) async {
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: const MaterialApp(home: Scaffold(body: OverviewScreen())),
        ),
      );
      await tester.scrollUntilVisible(find.text('What-if simulator'), 200);
      await tester.ensureVisible(find.text('What-if simulator'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('What-if simulator'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('No category change'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Food').last);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Keep all recurring payments'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('netflix').last);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Compare forecasts'));
      await tester.pumpAndSettle();
      expect(state.submitted, [
        {'kind': 'category', 'category': 'food', 'percent_change': -20},
        {'kind': 'cancel_recurring', 'merchant_norm': 'netflix'},
      ]);
      await tester.scrollUntilVisible(find.textContaining('With changes'), 150);
      expect(find.textContaining('₹4,000'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.textContaining('Add a balance'),
        150,
      );
      expect(find.textContaining('Add a balance'), findsOneWidget);
    },
  );
}
