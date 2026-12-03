import 'package:flutter/material.dart';

import '../core/rules.dart';
import 'theme.dart';

/// One-tap category chips, used wherever the user picks a category.
class CategoryPicker extends StatelessWidget {
  const CategoryPicker({super.key, required this.rules, required this.onPick, this.selected});

  final SharedRules rules;
  final String? selected;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    return Wrap(spacing: 8, runSpacing: 8, children: [
      for (final c in rules.categories)
        ChoiceChip(
          avatar: Icon(iconFor(c.id), size: 18, color: colorFor(c.id)),
          label: Text(c.name),
          selected: selected == c.id,
          onSelected: (_) => onPick(c.id),
        ),
    ]);
  }
}
