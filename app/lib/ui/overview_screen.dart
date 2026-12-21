import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/money.dart';
import '../state/app_state.dart';
import 'theme.dart';
import 'transactions_screen.dart';
import 'what_if_screen.dart';

class OverviewScreen extends StatelessWidget {
  const OverviewScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = Theme.of(context).textTheme;

    return RefreshIndicator(
      onRefresh: state.refresh,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        if (state.userName.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Text('Hi, ${state.userName}', style: t.headlineSmall),
          ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.tune),
            title: const Text('What-if simulator'),
            subtitle: const Text('See how spending changes could affect this month.'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => const WhatIfScreen(),
            )),
          ),
        ),
        _CategoriesCard(rows: state.annualSpendingByCategory),
      ]),
    );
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
