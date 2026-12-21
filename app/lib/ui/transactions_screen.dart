import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/money.dart';
import '../data/models.dart';
import '../state/app_state.dart';
import 'category_picker.dart';
import 'review_screen.dart';
import 'theme.dart';
import 'test_message_screen.dart';

class TransactionsScreen extends StatelessWidget {
  const TransactionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final txns = state.transactions;
    final text = Theme.of(context).textTheme;
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Row(children: [
              Expanded(child: Text('Transactions', style: text.headlineSmall)),
              FilledButton(onPressed: () => openSmsSimulator(context), child: const Text('Process SMS')),
            ]),
          ),
          const TabBar(tabs: [Tab(text: 'Ledger'), Tab(text: 'Monthly')]),
          Expanded(
            child: TabBarView(
              children: [
                RefreshIndicator(
                  onRefresh: state.scanInbox,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      const Padding(padding: EdgeInsets.fromLTRB(12, 8, 12, 0), child: ReviewBanner()),
                      if (txns.isEmpty)
                        const Padding(padding: EdgeInsets.all(24), child: Text(
                            'No transactions yet. Allow SMS access or load demo data in Settings.')),
                      ..._datedTransactions(context, txns, state.dailyTotals),
                    ],
                  ),
                ),
                RefreshIndicator(
                  onRefresh: state.scanInbox,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      for (final month in state.monthlyTotals.entries)
                        ListTile(
                          title: Text(monthYear(month.key)),
                          subtitle: Text(_expenseLabel(month.value)),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(rupees(month.value.expenses, decimals: true), style: text.titleMedium),
                              const Icon(Icons.chevron_right),
                            ],
                          ),
                          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                            builder: (_) => SpendingPeriod(
                              start: month.key,
                              end: DateTime(month.key.year, month.key.month + 1),
                              periodLabel: monthYear(month.key),
                            ),
                          )),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Iterable<Widget> _datedTransactions(
  BuildContext context,
  List<Txn> transactions,
  Map<DateTime, ({int outflow, int expenses})> dailyTotals,
) sync* {
  final style = Theme.of(context).textTheme.labelLarge;
  DateTime? previousDay;
  for (final txn in transactions) {
    final date = DateTime(txn.ts.year, txn.ts.month, txn.ts.day);
    if (date != previousDay) {
      previousDay = date;
      final totals = dailyTotals[date] ?? (outflow: 0, expenses: 0);
      yield Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Row(children: [
          Expanded(child: Text(dayMonth(date), style: style)),
          Flexible(
            flex: 3,
            child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text('Net expenses ${rupees(totals.expenses, decimals: true)}', style: style),
              if (totals.outflow != totals.expenses)
                Text(_cashFlowLabel(totals.outflow), style: Theme.of(context).textTheme.bodySmall),
            ]),
          ),
        ]),
      );
    }
    yield Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
      child: Card(child: TransactionTile(txn: txn)),
    );
  }
}

String _cashFlowLabel(int outflow) =>
    '${outflow < 0 ? 'Net received' : 'Net cash outflow'} ${netOutflowAmount(outflow)}';

String _expenseLabel(({int expenses, int outflow}) totals) =>
    totals.expenses == totals.outflow ? 'Net expenses' : 'Net expenses\n${_cashFlowLabel(totals.outflow)}';

class SpendingPeriod extends StatefulWidget {
  const SpendingPeriod({
    super.key, required this.start, required this.end, required this.periodLabel, this.category,
  });
  final DateTime start;
  final DateTime end;
  final String periodLabel;
  final String? category;

  @override
  State<SpendingPeriod> createState() => _SpendingPeriodState();
}

class _SpendingPeriodState extends State<SpendingPeriod> {
  List<Txn>? _lastReload;
  late Future<List<Txn>> _transactions;

  Future<List<Txn>> _load(AppState state) =>
      state.repo.transactionsInPeriod(widget.start, widget.end, expenseCategory: widget.category);

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    if (!identical(_lastReload, state.transactions)) {
      _lastReload = state.transactions;
      _transactions = _load(state);
    }
    final category = widget.category;
    return Scaffold(
      appBar: AppBar(title: Text(category == null ? widget.periodLabel : state.rules.categoryName(category))),
      body: FutureBuilder<List<Txn>>(
        future: _transactions,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: TextButton(
                onPressed: () => setState(() {
                  _transactions = _load(state);
                }),
                child: const Text('Retry loading transactions'),
              ),
            );
          }
          final transactions = snapshot.data;
          if (transactions == null) return const Center(child: CircularProgressIndicator());
          if (transactions.isEmpty) return const Center(child: Text('No matching transactions.'));
          final totals = <DateTime, ({int outflow, int expenses})>{};
          if (category != null) {
            for (final txn in transactions) {
              final date = DateTime(txn.ts.year, txn.ts.month, txn.ts.day);
              final amount = (totals[date]?.expenses ?? 0) + txn.netSpendPaise;
              totals[date] = (outflow: amount, expenses: amount);
            }
          }
          final items = [
            Padding(
              padding: const EdgeInsets.all(16),
              child: category == null
                  ? _MonthlyCategoryChart(
                      transactions: transactions,
                      onCategoryTap: (id) => Navigator.of(context).push(MaterialPageRoute<void>(
                        builder: (_) => SpendingPeriod(
                          start: widget.start, end: widget.end, periodLabel: widget.periodLabel, category: id,
                        ),
                      )),
                    )
                  : Card(
                      child: ListTile(
                        title: Text(widget.periodLabel),
                        subtitle: const Text('Net expenses'),
                        trailing: Text(rupees(
                          transactions.fold(0, (sum, txn) => sum + txn.netSpendPaise), decimals: true,
                        )),
                      ),
                    ),
            ),
            ..._datedTransactions(context, transactions, category == null ? state.dailyTotals : totals),
          ];
          return ListView.builder(
            itemCount: items.length,
            itemBuilder: (context, index) => items[index],
          );
        },
      ),
    );
  }
}

class _MonthlyCategoryChart extends StatelessWidget {
  const _MonthlyCategoryChart({required this.transactions, required this.onCategoryTap});
  final List<Txn> transactions;
  final ValueChanged<String> onCategoryTap;

  @override
  Widget build(BuildContext context) {
    final rules = context.read<AppState>().rules;
    final theme = Theme.of(context);
    final totals = <String, int>{};
    for (final txn in transactions) {
      final delta = txn.netSpendPaise;
      if (delta == 0) continue;
      final category = txn.categoryId ?? 'unknown';
      totals.update(category, (total) => total + delta, ifAbsent: () => delta);
    }
    final categories = totals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final slices = categories.where((entry) => entry.value > 0).toList();
    final total = slices.fold(0, (sum, entry) => sum + entry.value);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Net spending by category', style: theme.textTheme.titleMedium),
            Text(rupees(totals.values.fold(0, (sum, value) => sum + value), decimals: true),
                style: theme.textTheme.titleLarge),
            const SizedBox(height: 12),
            if (slices.isEmpty)
              const Text('No category has positive net spending this month.')
            else ...[
              Center(
                child: CustomPaint(
                  painter: _CategoryPiePainter(slices: slices, total: total),
                  size: const Size.square(150),
                ),
              ),
              const SizedBox(height: 16),
            ],
            for (final entry in categories)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: Icon(Icons.circle, size: 12, color: colorFor(entry.key)),
                title: Text(rules.categoryName(entry.key)),
                trailing: Text(rupees(entry.value, decimals: true)),
                onTap: () => onCategoryTap(entry.key),
              ),
          ],
        ),
      ),
    );
  }
}

class _CategoryPiePainter extends CustomPainter {
  const _CategoryPiePainter({required this.slices, required this.total});
  final List<MapEntry<String, int>> slices;
  final int total;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final paint = Paint();
    var start = -math.pi / 2;
    for (final slice in slices) {
      final sweep = 2 * math.pi * slice.value / total;
      paint.color = colorFor(slice.key);
      canvas.drawArc(rect, start, sweep, true, paint);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_CategoryPiePainter oldDelegate) => oldDelegate.slices != slices;
}

class TransactionTile extends StatelessWidget {
  const TransactionTile({super.key, required this.txn});
  final Txn txn;

  @override
  Widget build(BuildContext context) {
    final state = context.read<AppState>();
    final scheme = Theme.of(context).colorScheme;
    final needsPick = txn.categorySource == 'pending' || txn.categorySource == 'unknown';
    final category = needsPick ? null : txn.categoryId;
    final label = needsPick
        ? 'Tap to choose a category'
        : state.rules.categoryName(category) +
            switch (txn.categorySource) {
              'model' when txn.confidence != null => ' · ${(txn.confidence! * 100).round()}% sure',
              'keyword' => ' · from the shop\'s name',
              _ => '',
            };
    final amount = '${txn.isDebit ? '-' : '+'}${rupees(txn.amountPaise, decimals: true)}';
    return ListTile(
      leading: Container(
        width: 40, height: 40,
        decoration: BoxDecoration(color: scheme.primaryContainer, borderRadius: BorderRadius.circular(12)),
        child: Icon(iconFor(category), color: scheme.onPrimaryContainer, size: 20),
      ),
      title: Text(txn.payeeLabel,
          maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(txn.isSelfTransfer ? 'Between your own accounts' : label),
      trailing: Column(mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end, children: [
        Text(amount, style: TextStyle(fontWeight: FontWeight.w700,
            color: txn.isDebit ? scheme.onSurface : scheme.primary)),
        Text(txn.mode.toUpperCase(), style: Theme.of(context).textTheme.labelSmall),
      ]),
      onTap: () => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (_) => ChangeNotifierProvider.value(value: state, child: _CategorySheet(txn: txn)),
      ),
    );
  }
}

class _CategorySheet extends StatelessWidget {
  const _CategorySheet({required this.txn});
  final Txn txn;

  @override
  Widget build(BuildContext context) {
    final state = context.read<AppState>();
    final t = Theme.of(context).textTheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(txn.payeeLabel, style: t.titleMedium),
          Text('${rupees(txn.amountPaise, decimals: true)} · ${dayMonth(txn.ts)} ${timeOfDay(txn.ts)} · '
              '${txn.mode.toUpperCase()}'),
          const SizedBox(height: 12),
          Text('Choose a category for this payment.', style: t.bodySmall),
          const SizedBox(height: 12),
          CategoryPicker(
            rules: state.rules,
            selected: txn.categoryId,
            onPick: (c) async {
              final category = state.rules.categoryName(c);
              final messenger = ScaffoldMessenger.of(context);
              final navigator = Navigator.of(context);
              final allForMerchant = txn.merchantKey.isEmpty
                  ? false
                  : await chooseCategoryScope(context, category);
              if (allForMerchant == null || !context.mounted) return;
              await state.correct(txn, c, allForMerchant: allForMerchant);
              if (!context.mounted) return;
              navigator.pop();
              messenger.showSnackBar(SnackBar(
                content: Text(allForMerchant
                    ? '$category saved as the merchant default.'
                    : '$category saved for this transaction.'),
              ));
            },
          ),
        ]),
      ),
    );
  }
}
