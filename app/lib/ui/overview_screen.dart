import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/money.dart';
import '../state/app_state.dart';
import 'dashboard_layout.dart';
import 'test_message_screen.dart';
import 'theme.dart';
import 'transactions_screen.dart';
import 'what_if_screen.dart';

class OverviewScreen extends StatelessWidget {
  const OverviewScreen({super.key, this.openInsights, this.openTransactions, this.openSettings});
  final VoidCallback? openInsights;
  final VoidCallback? openTransactions;
  final VoidCallback? openSettings;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = Theme.of(context).textTheme;
    final forecast = state.insights?['forecast'] as Map<String, dynamic>?;
    final projected = forecast?['projected_month_end_paise'] as int?;
    final subscriptions = state.insightItems('recurring').where((row) => row['kind'] == 'subscription');
    final subscriptionCost = subscriptions.fold(0, (sum, row) => sum + (row['monthly_cost_paise'] as int));
    final now = DateTime.now();
    final food = state.monthSummary.food;
    final foodBudget = state.foodBudgetPaise;
    return DashboardPage(onRefresh: state.refresh, children: [
      Text(dayMonth(now), style: t.labelLarge),
      const SizedBox(height: 4),
      Text(state.userName.isEmpty ? 'Overview' : 'Hi, ${state.userName}', style: t.headlineLarge),
      const SizedBox(height: 24),
      LayoutBuilder(builder: (context, bounds) {
        final allowance = _SafeToSpendCard(onSettings: openSettings);
        final process = DashboardCard(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Chip(avatar: Icon(Icons.sms_outlined, size: 16), label: Text('Bank SMS')),
            const SizedBox(height: 12),
            Text('Process a transaction', style: t.titleLarge),
            const SizedBox(height: 6),
            const Text('Try a sample bank message or paste one to see how it becomes a transaction.'),
            const SizedBox(height: 20),
            FilledButton.icon(
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text('Simulate SMS'),
              onPressed: () => openSmsSimulator(context),
            ),
          ],
        ));
        if (bounds.maxWidth < 700) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            allowance, const SizedBox(height: 16), process,
          ]);
        }
        return IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(flex: 5, child: allowance),
          const SizedBox(width: 16),
          Expanded(flex: 3, child: process),
        ]));
      }),
      const SizedBox(height: 24),
      Row(children: [
        Expanded(child: Text('Spending plan', style: t.headlineSmall)),
        if (openInsights != null) TextButton(onPressed: openInsights, child: const Text('View insights')),
      ]),
      const SizedBox(height: 12),
      DashboardGrid(columns: 4, minWidth: 165, children: [
        _Metric('Total spent', rupees(state.monthSummary.spent), monthYear(now)),
        _Metric('Money received', rupees(state.monthSummary.received), 'Excludes refunds and own transfers'),
        _Metric('Projected', projected == null ? '—' : rupees(projected), 'Month-end spending'),
        _Metric('Subscriptions', state.insights == null ? '—' : rupees(subscriptionCost),
            '${subscriptions.length} detected · monthly cost'),
      ]),
      const SizedBox(height: 16),
      DashboardGrid(children: [
        DashboardCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Food budget', style: t.titleLarge),
          const SizedBox(height: 6),
          Text(foodBudget > 0 ? '${rupees(food)} of ${rupees(foodBudget)} this month' :
              '${rupees(food)} spent on food this month'),
          const SizedBox(height: 12),
          if (foodBudget > 0)
            LinearProgressIndicator(value: (food / foodBudget).clamp(0.0, 1.0), minHeight: 8)
          else if (openSettings != null)
            OutlinedButton(onPressed: openSettings, child: const Text('Set food budget')),
        ])),
        DashboardCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text('Recent activity', style: t.titleLarge)),
            if (openTransactions != null)
              TextButton(onPressed: openTransactions, child: const Text('View all')),
          ]),
          if (state.transactions.isEmpty) const Text('No transactions yet.'),
          for (final txn in state.transactions.take(3)) TransactionTile(txn: txn),
        ])),
      ]),
      const SizedBox(height: 16),
      Card(
        child: ListTile(
          leading: const Icon(Icons.tune),
          title: const Text('What-if simulator'),
          subtitle: const Text('Compare how spending changes could affect this month.'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => const WhatIfScreen(),
          )),
        ),
      ),
      const SizedBox(height: 16),
      _CategoriesCard(rows: state.annualSpendingByCategory),
    ]);
  }
}

class _Metric extends StatelessWidget {
  const _Metric(this.label, this.value, this.detail);
  final String label, value, detail;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return DashboardCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: t.labelLarge),
      const SizedBox(height: 6),
      Text(value, style: t.headlineSmall),
      const SizedBox(height: 4),
      Text(detail, style: t.bodySmall),
    ]));
  }
}

class _SafeToSpendCard extends StatelessWidget {
  const _SafeToSpendCard({this.onSettings});
  final VoidCallback? onSettings;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final safe = state.safeToSpend;
    final cash = state.balancePaise;
    final t = Theme.of(context).textTheme;
    final bills = safe?.bills;
    return DashboardCard(color: dashboardInk, child: DefaultTextStyle.merge(
      style: const TextStyle(color: Colors.white),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Safe to spend', style: TextStyle(color: dashboardMint, fontWeight: FontWeight.w700)),
        const SizedBox(height: 16),
        Text(safe == null ? '—' : rupees(safe.total), style: t.displaySmall?.copyWith(
          color: Colors.white, fontWeight: FontWeight.w800, letterSpacing: -1.8,
        )),
        const SizedBox(height: 4),
        Text(safe == null ? 'Add an available balance to calculate your allowance.' :
            bills == null ? 'Before upcoming bills. Refresh insights for a bill-adjusted allowance.' :
            'After ${rupees(bills)} in upcoming bills and your savings reserve.',
            style: const TextStyle(color: dashboardMint)),
        if (safe != null) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: Colors.white12, borderRadius: BorderRadius.circular(12)),
            child: Row(children: [
              Expanded(child: Text('Per day until month-end\n${safe.days} days remaining')),
              Text('${rupees(safe.daily)}/day',
                  style: const TextStyle(color: dashboardMint, fontWeight: FontWeight.bold)),
            ]),
          ),
          const SizedBox(height: 16),
          Wrap(spacing: 24, runSpacing: 8, children: [
            Text('Available cash\n${rupees(cash!)}'),
            Text('Reserved\n${rupees(state.savingsTargetPaise)}'),
          ]),
        ],
        if (onSettings != null)
          TextButton(
            style: TextButton.styleFrom(foregroundColor: dashboardMint),
            onPressed: onSettings, child: Text(cash == null ? 'Set balance' : 'Edit balance and reserve'),
          ),
      ]),
    ));
  }
}

class _CategoriesCard extends StatelessWidget {
  const _CategoriesCard({required this.rows});
  final List<Map<String, Object?>> rows;

  @override
  Widget build(BuildContext context) {
    final state = context.read<AppState>();
    final t = Theme.of(context).textTheme;
    final spend = rows.where((r) => (r['spent_paise'] as int) != 0).toList();
    final total = rows.fold(0, (sum, row) => sum + (row['spent_paise'] as int));
    final top = spend.isEmpty || (spend.first['spent_paise'] as int) <= 0
        ? 1
        : spend.first['spent_paise'] as int;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Where it went', style: t.titleMedium),
          const SizedBox(height: 4),
          Text('Net expenses since 1 Jan ${state.annualStart.year}', style: t.bodySmall),
          Text(rupees(total, decimals: true), style: t.titleLarge),
          const SizedBox(height: 12),
          for (final r in spend)
            InkWell(
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => SpendingPeriod(
                  start: state.annualStart,
                  end: state.annualEnd,
                  periodLabel: 'Since 1 Jan ${state.annualStart.year}',
                  category: r['category'] as String,
                ),
              )),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(children: [
                Icon(iconFor(r['category'] as String), size: 20, color: colorFor(r['category'] as String)),
                const SizedBox(width: 8),
                SizedBox(width: 110, child: Text(state.rules.categoryName(r['category'] as String))),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: ((r['spent_paise'] as int) / top).clamp(0.0, 1.0),
                      minHeight: 10,
                      color: colorFor(r['category'] as String),
                      backgroundColor: Colors.transparent,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 100,
                  child: Text(rupees(r['spent_paise'] as int, decimals: true), textAlign: TextAlign.end),
                ),
                const Icon(Icons.chevron_right, size: 16),
              ]),
              ),
            ),
        ]),
      ),
    );
  }
}
