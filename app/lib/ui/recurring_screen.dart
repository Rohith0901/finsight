import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/money.dart';
import '../state/app_state.dart';
import 'dashboard_layout.dart';
import 'theme.dart';

class RecurringScreen extends StatelessWidget {
  const RecurringScreen({super.key});

  Future<void> _editUsage(BuildContext context, AppState state, String merchant) async {
    var value = '${state.monthlySubscriptionUses[merchant] ?? ''}';
    final form = GlobalKey<FormState>();
    final usage = await showDialog<int>(context: context, builder: (context) => AlertDialog(
      title: const Text('Monthly usage'),
      content: Form(key: form, child: TextFormField(
        initialValue: value,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(labelText: 'Uses per month', helperText: 'Enter 0 to clear'),
        onChanged: (text) => value = text,
        validator: (text) {
          final count = int.tryParse(text?.trim() ?? '');
          return count == null || count < 0 || count > 10000 ? 'Enter a number from 0 to 10,000' : null;
        },
      )),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: () {
          if (form.currentState!.validate()) Navigator.pop(context, int.parse(value.trim()));
        }, child: const Text('Save')),
      ],
    ));
    if (usage != null && context.mounted) await state.saveSubscriptionUses(merchant, usage);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final theme = Theme.of(context);
    final t = theme.textTheme;
    final items = [...state.insightItems('recurring')]
      ..sort((a, b) => (a['next_due'] as String).compareTo(b['next_due'] as String));
    final names = {for (final txn in state.transactions) txn.merchantNorm: txn.payeeLabel};
    return DashboardPage(onRefresh: state.refresh, children: [
      Text('Subscriptions', style: t.headlineLarge),
      const SizedBox(height: 8),
      const Text('Detected subscriptions and recurring bills, based on your payment history.'),
      const SizedBox(height: 20),
      if (items.isEmpty)
        DashboardCard(child: Text(state.server.isComplete
            ? 'No recurring payments detected yet. Refresh after importing payment history.'
            : 'Connect to the FinSight server in Settings to detect recurring payments.')),
      DashboardGrid(children: [
        for (final item in items)
          DashboardCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              CircleAvatar(backgroundColor: dashboardInk, foregroundColor: dashboardMint,
                  child: Icon(iconFor(item['category'] as String?))),
              const Spacer(),
              Chip(label: Text((item['confidence'] as num) >= .8 ? 'High confidence' : 'Possible match')),
            ]),
            const SizedBox(height: 12),
            Text(names[item['merchant_norm']] ?? item['merchant_norm'] as String, style: t.titleLarge),
            Text('${rupees(item['median_amount_paise'] as int)} · ${item['period']} · '
                '${item['occurrences']} payments${item['kind'] == 'bill' ? ' · bill' : ''}'),
            const Divider(height: 24),
            Row(children: [
              Expanded(child: Text('Next expected\n${dayMonth(DateTime.parse(item['next_due'] as String))}')),
              Expanded(child: Text('Annual cost\n${rupees(item['yearly_cost_paise'] as int)}')),
            ]),
            if (item['kind'] == 'subscription') ...[
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => _editUsage(context, state, item['merchant_norm'] as String),
                child: const Text('Edit monthly usage'),
              ),
            ],
          ])),
      ]),
    ]);
  }
}
