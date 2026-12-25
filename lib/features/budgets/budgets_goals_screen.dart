import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../models/budget_model.dart';
import '../../models/savings_goal_model.dart';
import '../../providers/app_state_provider.dart';
import '../../providers/finance_provider.dart';
import '../../widgets/category_icon.dart';
import '../../widgets/empty_state_svg.dart';
import 'goal_editor_sheet.dart';

class BudgetsGoalsScreen extends StatelessWidget {
  const BudgetsGoalsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceProvider>();
    final appState = context.watch<AppStateProvider>();
    final theme = Theme.of(context);
    final monthKey = Formatters.monthKey(DateTime.now());
    final monthBudgets =
        finance.budgets.where((b) => b.monthKey == monthKey).toList();

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 18,
        title: const Text('Budgets & Goals'),
        actions: [
          IconButton(
            tooltip: 'Add Budget',
            icon: const Icon(Icons.add_chart_rounded),
            onPressed: () => _showBudgetDialog(context, finance, monthKey),
          ),
          IconButton(
            tooltip: 'New Savings Goal',
            icon: const Icon(Icons.flag_rounded),
            onPressed: () => GoalEditorSheet.show(context),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 100),
        children: [
          Row(
            children: [
              Text(
                'Monthly Budgets',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: () => _showBudgetDialog(context, finance, monthKey),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Set limit'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (monthBudgets.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Text('No monthly budgets set yet. Tap "Set limit".'),
              ),
            )
          else
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    for (int i = 0; i < monthBudgets.length; i++) ...[
                      _BudgetRow(
                        budget: monthBudgets[i],
                        spent: finance.spentForCategory(
                          monthBudgets[i].categoryId,
                          monthKey,
                        ),
                        finance: finance,
                        currencySymbol: appState.currencySymbol,
                        onEdit: () => _showBudgetDialog(
                          context,
                          finance,
                          monthKey,
                          existing: monthBudgets[i],
                        ),
                      ),
                      if (i < monthBudgets.length - 1)
                        const Divider(height: 22),
                    ],
                  ],
                ),
              ),
            ),
          const SizedBox(height: 24),
          Row(
            children: [
              Text(
                'Savings Goals',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: () => GoalEditorSheet.show(context),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('New goal'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (finance.goals.isEmpty)
            const EmptyStateSvg(
              svgAsset: EmptyStateSvg.goalTrophySvg,
              title: 'Set your first savings goal',
              subtitle: 'Add a cover photo for your dream laptop, bike, or trip.',
            )
          else
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 0.84,
              ),
              itemCount: finance.goals.length,
              itemBuilder: (context, idx) {
                return _GoalCard(
                  goal: finance.goals[idx],
                  currencySymbol: appState.currencySymbol,
                  onTap: () => _showGoalActions(
                    context,
                    finance,
                    finance.goals[idx],
                    appState.currencySymbol,
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  void _showBudgetDialog(
    BuildContext context,
    FinanceProvider finance,
    String monthKey, {
    BudgetModel? existing,
  }) {
    final expenseCats =
        finance.categories.where((c) => c.type != 'income').toList();
    String selectedCatId = existing?.categoryId ??
        (expenseCats.isNotEmpty ? expenseCats.first.id : 'cat_food');
    final limitCtrl = TextEditingController(
      text: existing != null ? existing.monthlyLimit.toStringAsFixed(0) : '',
    );

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing != null ? 'Update Budget' : 'New Category Budget'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              initialValue: selectedCatId,
              decoration: const InputDecoration(labelText: 'Category'),
              items: expenseCats
                  .map(
                    (c) => DropdownMenuItem(value: c.id, child: Text(c.name)),
                  )
                  .toList(),
              onChanged: (val) {
                if (val != null) selectedCatId = val;
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: limitCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Monthly Limit (LKR)',
                hintText: 'e.g. 25000',
              ),
            ),
          ],
        ),
        actions: [
          if (existing != null)
            TextButton(
              onPressed: () async {
                await finance.deleteBudget(existing.id);
                if (ctx.mounted) Navigator.pop(ctx);
              },
              style: TextButton.styleFrom(foregroundColor: AppColors.coral),
              child: const Text('Remove'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final limit = double.tryParse(limitCtrl.text.replaceAll(',', '')) ?? 0;
              if (limit <= 0) return;
              final budget = BudgetModel(
                id: existing?.id ?? const Uuid().v4(),
                categoryId: selectedCatId,
                monthlyLimit: limit,
                monthKey: monthKey,
              );
              await finance.saveBudget(budget);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _showGoalActions(
    BuildContext context,
    FinanceProvider finance,
    SavingsGoalModel goal,
    String symbol,
  ) {
    final amountCtrl = TextEditingController();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 20,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              goal.title,
              style: Theme.of(ctx)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              '${Formatters.currency(goal.savedAmount, symbol: symbol, showDecimals: false)} / ${Formatters.currency(goal.targetAmount, symbol: symbol, showDecimals: false)}',
            ),
            const SizedBox(height: 14),
            TextField(
              controller: amountCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Add contribution (LKR)',
                hintText: 'e.g. 5000',
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () async {
                  final amt =
                      double.tryParse(amountCtrl.text.replaceAll(',', '')) ?? 0;
                  if (amt <= 0) return;
                  await finance.contributeToGoal(goal.id, amt);
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.emerald,
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Add Money'),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      GoalEditorSheet.show(context, existing: goal);
                    },
                    icon: const Icon(Icons.edit_rounded, size: 18),
                    label: const Text('Edit'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      await finance.deleteGoal(goal.id);
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.coral,
                      side: const BorderSide(color: AppColors.coral),
                    ),
                    icon: const Icon(Icons.delete_outline_rounded, size: 18),
                    label: const Text('Delete'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _BudgetRow extends StatelessWidget {
  final BudgetModel budget;
  final double spent;
  final FinanceProvider finance;
  final String currencySymbol;
  final VoidCallback onEdit;

  const _BudgetRow({
    required this.budget,
    required this.spent,
    required this.finance,
    required this.currencySymbol,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final cat = finance.categoryById(budget.categoryId);
    final rawRatio = budget.monthlyLimit > 0 ? spent / budget.monthlyLimit : 0.0;
    final ratio = rawRatio.clamp(0.0, 1.0);
    final pct = (rawRatio * 100).round();

    final barColor = rawRatio >= 1.0
        ? AppColors.coral
        : rawRatio >= 0.8
            ? AppColors.amber
            : AppColors.emerald;

    return InkWell(
      onTap: onEdit,
      borderRadius: BorderRadius.circular(12),
      child: Column(
        children: [
          Row(
            children: [
              CategoryIconBadge(
                iconKey: cat.iconKey,
                colorValue: cat.colorValue,
                size: 38,
                iconSize: 19,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          cat.name,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        if (rawRatio >= 0.8) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: barColor.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              rawRatio >= 1.0 ? 'OVER' : '80%+',
                              style: TextStyle(
                                color: barColor,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    Text(
                      '${Formatters.currency(spent, symbol: currencySymbol, showDecimals: false)} of ${Formatters.currency(budget.monthlyLimit, symbol: currencySymbol, showDecimals: false)}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context)
                                .colorScheme
                                .onSurface
                                .withValues(alpha: 0.6),
                          ),
                    ),
                  ],
                ),
              ),
              Text(
                '$pct%',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: barColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: ratio),
              duration: const Duration(milliseconds: 500),
              builder: (context, val, _) {
                return LinearProgressIndicator(
                  value: val,
                  minHeight: 7,
                  backgroundColor: Theme.of(context)
                      .colorScheme
                      .onSurface
                      .withValues(alpha: 0.08),
                  color: barColor,
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _GoalCard extends StatelessWidget {
  final SavingsGoalModel goal;
  final String currencySymbol;
  final VoidCallback onTap;

  const _GoalCard({
    required this.goal,
    required this.currencySymbol,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = Color(goal.colorValue);
    final hasCover =
        goal.coverImagePath != null && File(goal.coverImagePath!).existsSync();

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 92,
              width: double.infinity,
              child: hasCover
                  ? Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.file(
                          File(goal.coverImagePath!),
                          fit: BoxFit.cover,
                        ),
                        Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.transparent,
                                Colors.black.withValues(alpha: 0.45),
                              ],
                            ),
                          ),
                        ),
                      ],
                    )
                  : Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            accent.withValues(alpha: 0.85),
                            accent.withValues(alpha: 0.45),
                          ],
                        ),
                      ),
                      child: Center(
                        child: Icon(
                          iconForKey(goal.iconKey),
                          color: Colors.white,
                          size: 38,
                        ),
                      ),
                    ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      goal.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              Formatters.compactCurrency(
                                goal.savedAmount,
                                symbol: currencySymbol,
                              ),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: accent,
                              ),
                            ),
                            Text(
                              '${(goal.progress * 100).round()}%',
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0, end: goal.progress),
                            duration: const Duration(milliseconds: 600),
                            builder: (context, val, _) {
                              return LinearProgressIndicator(
                                value: val,
                                minHeight: 6,
                                color: goal.isCompleted
                                    ? AppColors.emerald
                                    : accent,
                                backgroundColor:
                                    accent.withValues(alpha: 0.16),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Goal: ${Formatters.compactCurrency(goal.targetAmount, symbol: currencySymbol)}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontSize: 11,
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: 0.55),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
