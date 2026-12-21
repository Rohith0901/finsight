import 'package:finsight/api/api_client.dart';
import 'package:finsight/data/repository.dart';
import 'package:finsight/ingestion/normalizer.dart';
import 'package:finsight/ingestion/pipeline.dart';
import 'package:finsight/ingestion/sms_parser.dart';
import 'package:finsight/ingestion/sms_source.dart';
import 'package:finsight/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

void main() {
  test('daily and monthly totals offset debits with all credits across saved history', () async {
    final rules = loadRules();
    final repo = Repository(await openTestDb());
    final pipeline = IngestionPipeline(repo, SmsParser(rules.hints), Normalizer(rules, 'test'));
    final state = AppState(repo: repo, pipeline: pipeline, rules: rules);
    final october = DateTime(2026, 10, 15);
    final september = DateTime(2026, 9, 30);
    await pipeline.ingest(SmsMessage('VM-HDFCBK',
        'Money Sent! Rs 1.00 from HDFC Bank A/c **1234 to SWIGGY on 15-10-26. UPI Ref No 512345678901.',
        october));
    final base = Map<String, Object?>.of((await repo.db.query('transactions')).single)
      ..remove('id');
    final batch = repo.db.batch();

    void add(String fingerprint, DateTime day, Map<String, Object?> fields) {
      batch.insert('transactions', {
        ...base, 'fingerprint': fingerprint, 'ts': day.millisecondsSinceEpoch, ...fields,
      });
    }

    for (var i = 0; i < 300; i++) {
      add('payment-$i', october, {'display_name': 'UPI user'});
    }
    add('older', september, {'amount_paise': 4200});
    add('refund', october, {'direction': 'credit', 'is_refund': 1, 'amount_paise': 200});
    add('income', october, {'direction': 'credit', 'amount_paise': 50000});
    add('self-transfer', october, {'is_self_transfer': 1, 'amount_paise': 100000});
    await batch.commit(noResult: true);
    await state.load();

    expect(state.transactions, hasLength(300));
    expect(state.transactions.any((txn) => txn.payeeLabel == 'Unidentified user'), isTrue);
    expect(state.dailyTotals, {
      october: (outflow: -20100, expenses: 29900),
      september: (outflow: 4200, expenses: 4200),
    });
    expect(state.monthlyTotals, {
      DateTime(2026, 10): (outflow: -20100, expenses: 29900),
      DateTime(2026, 9): (outflow: 4200, expenses: 4200),
    });
    final octoberTransactions = await repo.transactionsInPeriod(DateTime(2026, 10), DateTime(2026, 11));
    expect(octoberTransactions, hasLength(304));
    expect(octoberTransactions.every((txn) => txn.ts.month == 10), isTrue);
    expect(await repo.transactionsInPeriod(DateTime(2026, 9), DateTime(2026, 10)), hasLength(1));
    await repo.db.insert('transactions', {
      ...base,
      'fingerprint': 'prior-year',
      'ts': DateTime(2025, 12, 31, 23, 59).millisecondsSinceEpoch,
      'amount_paise': 50000,
    });
    await repo.db.insert('transactions', {
      ...base,
      'fingerprint': 'first-of-year',
      'ts': DateTime(2026).millisecondsSinceEpoch,
      'amount_paise': 100,
    });
    expect(await repo.spendingByCategory(DateTime(2026), DateTime(2026, 10, 16)), [
      {'category': 'food', 'spent_paise': 34200},
    ]);
    final foodExpenses = await repo.transactionsInPeriod(
      DateTime(2026), DateTime(2026, 10, 16), expenseCategory: 'food',
    );
    expect(foodExpenses, hasLength(304));
    expect(foodExpenses.fold(0, (sum, txn) => sum + txn.netSpendPaise), 34200);
  });

  test('safe to spend reserves bills and savings and rejects yesterday’s forecast', () async {
    final rules = loadRules();
    final repo = Repository(await openTestDb());
    final state = AppState(repo: repo, rules: rules,
      pipeline: IngestionPipeline(repo, SmsParser(rules.hints), Normalizer(rules, 'test')));
    addTearDown(repo.db.close);
    addTearDown(state.dispose);
    expect(state.safeToSpend, isNull);

    await state.saveMoney(manualBalance: 1000000, savingsTarget: 200000);
    await state.saveBudgets(monthly: 1500000, food: 500000);
    final today = DateTime.now();
    state.insights = {
      'as_of': isoDate(today),
      'forecast': {'recurring_due_paise': 300000},
    };
    final safe = state.safeToSpend!;
    expect(safe.total, 500000);
    expect(safe.daily, 500000 ~/ safe.days);
    expect(safe.bills, 300000);

    state.insights!['as_of'] = '1999-01-01';
    expect(state.safeToSpend!.bills, isNull);
    expect(state.safeToSpend!.total, 800000);
    await state.saveMoney(manualBalance: 100, savingsTarget: 200);
    expect(state.safeToSpend!.total, 0);
    await state.load();
    expect(state.foodBudgetPaise, 500000);
    expect(state.monthlyBudgetPaise, 1500000);
  });

  test('a test message is recorded like a real SMS and the balance drops by the amount', () async {
    final rules = loadRules();
    final repo = Repository(await openTestDb());
    final state = AppState(
      repo: repo,
      pipeline: IngestionPipeline(repo, SmsParser(rules.hints), Normalizer(rules, 'test')),
      rules: rules,
    );

    // The bank reports a balance first, so the app knows account 4821.
    expect(
      await state.simulateSms('VM-HDFCBK',
          'Available balance in your A/c XX4821 is Rs 10,000.00 as on 01-10-26. -HDFC Bank'),
      startsWith('Balance update only'),
    );

    final samples = await state.sampleMessages();
    final upi = samples.first;
    expect(upi.$3, contains('**4821'));

    final result = await state.simulateSms(upi.$2, upi.$3);
    expect(result, contains('Debited ₹250.00: Swiggy, Food.'));
    expect(result, contains('Balance ₹10,000 → ₹9,750.'));

    // The same message again is recognised as a duplicate.
    expect(await state.simulateSms(upi.$2, upi.$3), startsWith('Already recorded'));

    // Remarks after a payee are cut off, so the person is recognised.
    final person = samples[3];
    expect(await state.simulateSms(person.$2, person.$3), contains('J Jothimani, Transfers.'));

    // OTPs are ignored.
    final otp = samples.last;
    expect(await state.simulateSms(otp.$2, otp.$3), contains('one-time password'));
  });
}
