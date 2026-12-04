import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/money.dart';
import '../data/models.dart';
import '../state/app_state.dart';
import 'category_picker.dart';
import 'review_screen.dart';
import 'theme.dart';

class TransactionsScreen extends StatelessWidget {
  const TransactionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final txns = state.transactions;
    final text = Theme.of(context).textTheme;
    if (txns.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            state.hasSmsPermission
                ? 'No bank transactions yet. Pull down on Overview after your next payment.'
                : 'No transactions yet. Allow SMS access or load demo data in Settings.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          const TabBar(tabs: [Tab(text: 'Transactions'), Tab(text: 'Monthly')]),
          Expanded(
            child: TabBarView(
              children: [
                RefreshIndicator(
                  onRefresh: state.scanInbox,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      const Padding(padding: EdgeInsets.fromLTRB(12, 8, 12, 0), child: ReviewBanner()),
                      ..._datedTransactions(context, txns, state.dailyNetOutflow),
                    ],
                  ),
                ),
                RefreshIndicator(
                  onRefresh: state.scanInbox,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      for (final month in state.monthlyNetOutflow.entries)
                        ListTile(
                          title: Text(monthYear(month.key)),
                          subtitle: Text(month.value < 0 ? 'Net received' : 'Net spending'),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(netOutflowAmount(month.value), style: text.titleMedium),
                              const Icon(Icons.chevron_right),
                            ],
                          ),
                          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                            builder: (_) => _MonthDetails(month: month.key),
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
  Map<DateTime, int> dailyNetOutflow,
) sync* {
  final style = Theme.of(context).textTheme.labelLarge;
  DateTime? previousDay;
  for (final txn in transactions) {
    final date = DateTime(txn.ts.year, txn.ts.month, txn.ts.day);
    if (date != previousDay) {
      previousDay = date;
      final net = dailyNetOutflow[date] ?? 0;
      final label = net < 0 ? 'Net received' : 'Net spent';
      yield Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Row(children: [
          Expanded(child: Text(dayMonth(date), style: style)),
          Text('$label ${netOutflowAmount(net)}', style: style),
        ]),
      );
    }
    yield TransactionTile(txn: txn);
  }
}

class _MonthDetails extends StatefulWidget {
  const _MonthDetails({required this.month});
  final DateTime month;

  @override
  State<_MonthDetails> createState() => _MonthDetailsState();
}

class _MonthDetailsState extends State<_MonthDetails> {
  List<Txn>? _lastReload;
  late Future<List<Txn>> _transactions;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    if (!identical(_lastReload, state.transactions)) {
      _lastReload = state.transactions;
      _transactions = state.repo.transactionsInMonth(widget.month);
    }
    return Scaffold(
      appBar: AppBar(title: Text(monthYear(widget.month))),
      body: FutureBuilder<List<Txn>>(
        future: _transactions,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: TextButton(
                onPressed: () => setState(() {
                  _transactions = state.repo.transactionsInMonth(widget.month);
                }),
                child: const Text('Retry loading transactions'),
              ),
            );
          }
          final transactions = snapshot.data;
          if (transactions == null) return const Center(child: CircularProgressIndicator());
          if (transactions.isEmpty) return const Center(child: Text('No transactions this month.'));
          final items = [
            Padding(
              padding: const EdgeInsets.all(16),
              child: _MonthlyCategoryChart(transactions: transactions),
            ),
            ..._datedTransactions(context, transactions, state.dailyNetOutflow),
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
  const _MonthlyCategoryChart({required this.transactions});
  final List<Txn> transactions;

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
    final slices = totals.entries.where((entry) => entry.value > 0).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final total = slices.fold(0, (sum, entry) => sum + entry.value);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Net spending by category', style: theme.textTheme.titleMedium),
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
              for (final slice in slices)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(children: [
                    Icon(Icons.circle, size: 12, color: colorFor(slice.key)),
                    const SizedBox(width: 8),
                    Expanded(child: Text(rules.categoryName(slice.key))),
                    const SizedBox(width: 8),
                    Text(rupees(slice.value, decimals: true)),
                  ]),
                ),
            ],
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
      leading: CircleAvatar(
        backgroundColor: colorFor(category).withValues(alpha: 0.18),
        child: Icon(iconFor(category), color: colorFor(category)),
      ),
      title: Text(txn.payeeLabel,
          maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(txn.isSelfTransfer ? 'Between your own accounts' : label),
      trailing: Text(amount,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: txn.isDebit ? scheme.onSurface : Colors.green.shade700,
          )),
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
