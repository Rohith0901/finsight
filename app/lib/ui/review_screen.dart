import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/money.dart';
import '../state/app_state.dart';
import 'category_picker.dart';

/// Payments awaiting a category, grouped by shop where possible.
class ReviewScreen extends StatelessWidget {
  const ReviewScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = Theme.of(context).textTheme;
    final shops = state.shopsToReview;
    final unnamed = state.unnamedToReview;
    final messenger = ScaffoldMessenger.of(context);

    void saved(String what, String category, {bool remembered = true}) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(remembered
              ? '${state.rules.categoryName(category)} saved as the merchant default.'
              : '$what → ${state.rules.categoryName(category)}.'),
        ));
    }

    return Scaffold(
      appBar: AppBar(title: const Text('New shops')),
      body: shops.isEmpty && unnamed.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text('All caught up. Every payment has a category.',
                    style: t.bodyLarge, textAlign: TextAlign.center),
              ),
            )
          : ListView(padding: const EdgeInsets.all(16), children: [
              Text('Choose a category for the latest payment or save a default for the shop.',
                  style: t.bodyMedium),
              const SizedBox(height: 8),
              for (final s in shops)
                Card(
                  margin: const EdgeInsets.only(top: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(s.title, style: t.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 2),
                      Text(
                        '${s.count} ${s.count == 1 ? 'payment' : 'payments'} · '
                        '${rupees(s.totalPaise)} · last ${dayMonth(s.last)}',
                        style: t.bodySmall,
                      ),
                      const SizedBox(height: 12),
                      CategoryPicker(
                        rules: state.rules,
                        onPick: (c) async {
                          final allForMerchant = await chooseCategoryScope(
                            context, state.rules.categoryName(c), grouped: true,
                          );
                          if (allForMerchant == null || !context.mounted) return;
                          await state.categorizeShop(s, c, allForMerchant: allForMerchant);
                          if (!context.mounted) return;
                          saved(s.title, c, remembered: allForMerchant);
                        },
                      ),
                    ]),
                  ),
                ),
              if (unnamed.isNotEmpty) ...[
                const SizedBox(height: 24),
                Text('Payments without a shop name', style: t.titleSmall),
                Text('The bank message didn\'t say who was paid, so these are asked one by one.',
                    style: t.bodySmall),
                for (final x in unnamed)
                  Card(
                    margin: const EdgeInsets.only(top: 12),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(x.payeeLabel, style: t.titleMedium),
                        Text(
                          '${x.isDebit ? '-' : '+'}${rupees(x.amountPaise, decimals: true)} · '
                          '${dayMonth(x.ts)} ${timeOfDay(x.ts)} · ${x.mode.toUpperCase()}',
                          style: t.bodySmall,
                        ),
                        const SizedBox(height: 12),
                        CategoryPicker(
                          rules: state.rules,
                          onPick: (c) async {
                            await state.correct(x, c, allForMerchant: false);
                            if (!context.mounted) return;
                            saved('Payment', c, remembered: false);
                          },
                        ),
                      ]),
                    ),
                  ),
              ],
            ]),
    );
  }
}

/// The prompt shown on Overview and Spending while shops wait for a category.
class ReviewBanner extends StatelessWidget {
  const ReviewBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final n = state.toReviewCount;
    if (n == 0) return const SizedBox.shrink();
    final shops = state.shopsToReview.length;
    final title = shops > 0
        ? '$n new ${n == 1 ? 'shop needs' : 'shops need'} a category'
        : '$n ${n == 1 ? 'payment needs' : 'payments need'} a category';
    return Card(
      color: Theme.of(context).colorScheme.secondaryContainer,
      child: ListTile(
        leading: const Icon(Icons.storefront_outlined),
        title: Text(title),
        subtitle: const Text('Categorize a payment or set a shop default'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => openReview(context),
      ),
    );
  }
}

void openReview(BuildContext context) => Navigator.of(context)
    .push(MaterialPageRoute<void>(builder: (_) => const ReviewScreen()));
