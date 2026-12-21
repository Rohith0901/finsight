import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../core/money.dart';
import '../state/app_state.dart';

class WhatIfScreen extends StatefulWidget {
  const WhatIfScreen({super.key});

  @override
  State<WhatIfScreen> createState() => _WhatIfScreenState();
}

class _WhatIfScreenState extends State<WhatIfScreen> {
  String? _category;
  String? _merchant;
  int _reduction = 20;
  bool _running = false;
  String? _error;
  _Comparison? _result;

  void _update(VoidCallback change) {
    setState(() {
      change();
      _error = null;
      _result = null;
    });
  }

  Future<void> _simulate(String? merchant) async {
    final state = context.read<AppState>();
    final changes = [
      if (_category != null)
        {
          'kind': 'category',
          'category': _category,
          'percent_change': -_reduction,
        },
      if (merchant != null)
        {'kind': 'cancel_recurring', 'merchant_norm': merchant},
    ];
    setState(() {
      _running = true;
      _error = null;
      _result = null;
    });
    try {
      final result = _Comparison.fromJson(
        await state.simulateSpending(changes),
      );
      if (mounted) setState(() => _result = result);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not run the comparison. Try again.');
      }
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final theme = Theme.of(context);
    final categories = state.rules.categories.where((c) => c.id != 'income');
    final recurring = state.insights?['recurring'] as Map<String, dynamic>?;
    final items = (recurring?['items'] as List? ?? const [])
        .cast<Map<String, dynamic>>();
    final names = {
      for (final t in state.transactions) t.merchantNorm: t.payeeLabel,
    };
    final merchants = {
      for (final item in items)
        item['merchant_norm'] as String:
            names[item['merchant_norm']] ?? item['merchant_norm'] as String,
    };
    final merchant = merchants.containsKey(_merchant) ? _merchant : null;
    final ready = state.server.isComplete && state.transactions.isNotEmpty;

    return Scaffold(
      appBar: AppBar(title: const Text('What-if simulator')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Compare a spending change with your current month-end forecast.',
          ),
          const SizedBox(height: 16),
          if (!state.server.isComplete)
            const Text(
              'Connect to the FinSight server in Settings to run a comparison.',
            )
          else if (state.transactions.isEmpty)
            const Text('Import transactions or load demo data first.'),
          const SizedBox(height: 8),
          InputDecorator(
            decoration: const InputDecoration(labelText: 'Category to reduce'),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                isExpanded: true,
                value: _category ?? '',
                items: [
                  const DropdownMenuItem(
                    value: '',
                    child: Text('No category change'),
                  ),
                  for (final category in categories)
                    DropdownMenuItem(
                      value: category.id,
                      child: Text(category.name),
                    ),
                ],
                onChanged: _running
                    ? null
                    : (value) =>
                          _update(() => _category = value == '' ? null : value),
              ),
            ),
          ),
          if (_category != null) ...[
            const SizedBox(height: 12),
            Text('Reduce spending by $_reduction%'),
            Slider(
              value: _reduction.toDouble(),
              min: 5,
              max: 100,
              divisions: 19,
              label: '$_reduction%',
              onChanged: _running
                  ? null
                  : (value) => _update(() => _reduction = value.round()),
            ),
          ],
          if (merchants.isNotEmpty) ...[
            const SizedBox(height: 16),
            InputDecorator(
              decoration: const InputDecoration(
                labelText: 'Recurring payment to remove',
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  isExpanded: true,
                  value: merchant ?? '',
                  items: [
                    const DropdownMenuItem(
                      value: '',
                      child: Text('Keep all recurring payments'),
                    ),
                    for (final entry in merchants.entries)
                      DropdownMenuItem(
                        value: entry.key,
                        child: Text(
                          entry.value,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: _running
                      ? null
                      : (value) => _update(
                          () => _merchant = value == '' ? null : value,
                        ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          FilledButton(
            onPressed:
                ready && !_running && (_category != null || merchant != null)
                ? () => _simulate(merchant)
                : null,
            child: Text(_running ? 'Calculating…' : 'Compare forecasts'),
          ),
          if (_running) const LinearProgressIndicator(),
          if (_error case final error?)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                error,
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ),
          if (_result case final result?) ...[
            const SizedBox(height: 16),
            _ForecastComparison(result: result),
          ],
        ],
      ),
    );
  }
}

class _Comparison {
  _Comparison.fromJson(Map<String, dynamic> json)
    : baseline = _Scenario.fromJson(json['baseline'] as Map<String, dynamic>),
      scenario = _Scenario.fromJson(json['scenario'] as Map<String, dynamic>),
      savingsThisMonth = json['saving_this_month_paise'] as int,
      monthlySavings = json['saving_per_month_paise'] as int,
      notes = List<String>.from(json['notes'] as List);

  final _Scenario baseline;
  final _Scenario scenario;
  final int savingsThisMonth;
  final int monthlySavings;
  final List<String> notes;
}

class _Scenario {
  _Scenario.fromJson(Map<String, dynamic> json)
    : monthEnd = json['projected_month_end_paise'] as int,
      safeDaily = json['safe_daily_paise'] as int?;

  final int monthEnd;
  final int? safeDaily;
}

class _ForecastComparison extends StatelessWidget {
  const _ForecastComparison({required this.result});

  final _Comparison result;

  @override
  Widget build(BuildContext context) {
    final currentDaily = result.baseline.safeDaily;
    final simulatedDaily = result.scenario.safeDaily;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Month-end spending',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text('Current forecast  ${rupees(result.baseline.monthEnd)}'),
            Text('With changes  ${rupees(result.scenario.monthEnd)}'),
            const SizedBox(height: 8),
            Text(
              'Estimated savings this month  ${rupees(result.savingsThisMonth)}',
            ),
            Text('Estimated monthly savings  ${rupees(result.monthlySavings)}'),
            const SizedBox(height: 8),
            if (currentDaily != null && simulatedDaily != null)
              Text(
                'Daily safe-to-spend  ${rupees(currentDaily)} → ${rupees(simulatedDaily)}',
              )
            else
              const Text(
                'Add a balance in Settings to compare daily safe-to-spend.',
              ),
            if (result.notes.isNotEmpty) const SizedBox(height: 12),
            for (final note in result.notes) Text(note),
          ],
        ),
      ),
    );
  }
}
