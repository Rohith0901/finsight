import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/money.dart';
import '../state/app_state.dart';
import 'dashboard_layout.dart';
import 'what_if_screen.dart';

class InsightsScreen extends StatelessWidget {
  const InsightsScreen({super.key, required this.openRecurring});
  final VoidCallback openRecurring;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final theme = Theme.of(context);
    final t = theme.textTheme;
    final forecast = state.insights?['forecast'] as Map<String, dynamic>?;
    final forecasts = forecast == null ? null : forecast['projected_month_end_paise'] as int;
    final budget = state.monthlyBudgetPaise;
    final anomalies = state.insightItems('anomalies')
        .where((item) => !state.expectedExpenses.contains(item['id']));
    final subscriptions = state.insightItems('recurring').where((item) => item['kind'] == 'subscription');
    final names = {for (final txn in state.transactions) txn.merchantNorm: txn.payeeLabel};
    return DashboardPage(onRefresh: state.refresh, children: [
      Text('Insights', style: t.headlineLarge),
      const SizedBox(height: 8),
      const Text('See what drives your forecast and which payments are worth reviewing.'),
      const SizedBox(height: 20),
      if (state.insights == null)
        DashboardCard(child: Text(state.server.isComplete
            ? 'Refresh to calculate insights from your transactions.'
            : 'Connect to the FinSight server in Settings for forecasts, alerts, and subscriptions.'))
      else
        DashboardGrid(children: [
          if (forecasts != null)
            DashboardCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Month-end forecast', style: t.labelLarge),
              const SizedBox(height: 10),
              Text(rupees(forecasts), style: t.headlineSmall),
              const SizedBox(height: 6),
              Text('${rupees(forecast!['spent_so_far_paise'] as int)} spent so far, '
                  '${rupees(forecast['recurring_due_paise'] as int)} in upcoming bills.'),
              if (budget > 0) ...[
                const SizedBox(height: 12),
                LinearProgressIndicator(value: (forecasts / budget).clamp(0.0, 1.0),
                    color: forecasts > budget ? theme.colorScheme.error : null),
                const SizedBox(height: 6),
                Text(forecasts > budget
                    ? '${rupees(forecasts - budget)} above your ${rupees(budget)} plan'
                    : '${rupees(budget - forecasts)} below your ${rupees(budget)} plan'),
              ],
            ])),
          for (final item in anomalies)
            DashboardCard(
              color: theme.brightness == Brightness.light ? const Color(0xFFFFF1E7) : null,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Unusual spending', style: t.labelLarge),
                const SizedBox(height: 10),
                Text('${rupees(item['amount_paise'] as int)} in '
                    '${state.rules.categoryName(item['category'] as String?)}', style: t.titleLarge),
                const SizedBox(height: 6),
                Text(item['reason'] as String),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () => state.markExpenseExpected(item['id'] as String),
                  child: const Text('Mark as expected'),
                ),
              ]),
            ),
          for (final item in subscriptions)
            DashboardCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Subscription value', style: t.labelLarge),
              const SizedBox(height: 10),
              Text('${names[item['merchant_norm']] ?? item['merchant_norm']} costs '
                  '${rupees(item['yearly_cost_paise'] as int)} per year', style: t.titleLarge),
              const SizedBox(height: 6),
              if ((state.monthlySubscriptionUses[item['merchant_norm']] ?? 0) > 0)
                Text('${rupees((item['monthly_cost_paise'] as int) ~/
                    state.monthlySubscriptionUses[item['merchant_norm']]!, decimals: true)} per reported use')
              else
                const Text('Add monthly usage to see the estimated cost per use.'),
              const SizedBox(height: 12),
              OutlinedButton(onPressed: openRecurring, child: const Text('Review subscription')),
            ])),
        ]),
      const SizedBox(height: 16),
      Align(
        alignment: Alignment.centerLeft,
        child: FilledButton.tonalIcon(
          icon: const Icon(Icons.tune),
          label: const Text('What-if simulator'),
          onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => const WhatIfScreen(),
          )),
        ),
      ),
    ]);
  }
}
