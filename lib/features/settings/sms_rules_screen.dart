import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/theme/app_colors.dart';
import '../../models/sms_rule_model.dart';
import '../../providers/finance_provider.dart';

class SmsRulesScreen extends StatelessWidget {
  const SmsRulesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceProvider>();
    return Scaffold(
      appBar: AppBar(title: const Text('Custom SMS Rules')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddRuleDialog(context, finance),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Rule'),
      ),
      body: finance.smsRules.isEmpty
          ? const Center(child: Text('No custom rules yet.'))
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 90),
              itemCount: finance.smsRules.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, idx) {
                final rule = finance.smsRules[idx];
                final subtitle = switch (rule.ruleType) {
                  SmsRuleType.merchantCategory =>
                    'Map → ${finance.categoryById(rule.categoryId ?? 'cat_other').name}',
                  SmsRuleType.ignoreKeyword => 'Ignore matching SMS',
                  SmsRuleType.incomeKeyword => 'Classify as Income',
                  SmsRuleType.expenseKeyword => 'Classify as Expense',
                };
                final color = switch (rule.ruleType) {
                  SmsRuleType.merchantCategory => AppColors.indigo,
                  SmsRuleType.ignoreKeyword => AppColors.amber,
                  SmsRuleType.incomeKeyword => AppColors.emerald,
                  SmsRuleType.expenseKeyword => AppColors.coral,
                };
                return Card(
                  child: ListTile(
                    leading: Icon(Icons.rule_rounded, color: color),
                    title: Text(
                      '"${rule.keyword}"',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(subtitle),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Switch(
                          value: rule.enabled,
                          onChanged: (val) =>
                              finance.saveSmsRule(rule.copyWith(enabled: val)),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline_rounded,
                              color: AppColors.coral),
                          onPressed: () => finance.deleteSmsRule(rule.id),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }

  void _showAddRuleDialog(BuildContext context, FinanceProvider finance) {
    final kwCtrl = TextEditingController();
    SmsRuleType type = SmsRuleType.merchantCategory;
    String catId = finance.categories.isNotEmpty
        ? finance.categories.first.id
        : 'cat_food';

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('New SMS Rule'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: kwCtrl,
                decoration: const InputDecoration(
                  labelText: 'Keyword',
                  hintText: 'e.g., uber eats, promo, bonus',
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<SmsRuleType>(
                initialValue: type,
                decoration: const InputDecoration(labelText: 'Rule Action'),
                items: const [
                  DropdownMenuItem(
                    value: SmsRuleType.merchantCategory,
                    child: Text('Map merchant to category'),
                  ),
                  DropdownMenuItem(
                    value: SmsRuleType.ignoreKeyword,
                    child: Text('Ignore SMS containing keyword'),
                  ),
                  DropdownMenuItem(
                    value: SmsRuleType.incomeKeyword,
                    child: Text('Treat as Income'),
                  ),
                  DropdownMenuItem(
                    value: SmsRuleType.expenseKeyword,
                    child: Text('Treat as Expense'),
                  ),
                ],
                onChanged: (val) {
                  if (val != null) setState(() => type = val);
                },
              ),
              if (type == SmsRuleType.merchantCategory) ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: catId,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: finance.categories
                      .map(
                        (c) => DropdownMenuItem(
                          value: c.id,
                          child: Text(c.name),
                        ),
                      )
                      .toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => catId = val);
                  },
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final kw = kwCtrl.text.trim();
                if (kw.isEmpty) return;
                final rule = SmsRuleModel(
                  id: const Uuid().v4(),
                  keyword: kw,
                  ruleType: type,
                  categoryId:
                      type == SmsRuleType.merchantCategory ? catId : null,
                );
                await finance.saveSmsRule(rule);
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}
