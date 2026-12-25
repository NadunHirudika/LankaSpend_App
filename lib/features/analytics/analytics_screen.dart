import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../models/transaction_model.dart';
import '../../providers/app_state_provider.dart';
import '../../providers/finance_provider.dart';
import '../../widgets/category_icon.dart';
import '../../widgets/empty_state_svg.dart';

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  int _touchedPieIndex = -1;
  bool _monthlyMode = true;

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceProvider>();
    final appState = context.watch<AppStateProvider>();
    final theme = Theme.of(context);
    final now = DateTime.now();
    final currentMonthKey = Formatters.monthKey(now);

    final monthExpenses = finance.transactions
        .where((t) =>
            t.type == TransactionType.expense &&
            Formatters.monthKey(t.dateTime) == currentMonthKey)
        .toList();

    final totalExpense = monthExpenses.fold<double>(0, (s, t) => s + t.amount);
    final totalIncome = finance.monthlyIncome(now);

    // Aggregate expenses by category
    final catTotals = <String, double>{};
    final merchantTotals = <String, double>{};
    for (final tx in monthExpenses) {
      catTotals[tx.categoryId] = (catTotals[tx.categoryId] ?? 0) + tx.amount;
      merchantTotals[tx.merchant] =
          (merchantTotals[tx.merchant] ?? 0) + tx.amount;
    }

    final sortedCats = catTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final sortedMerchants = merchantTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 18,
        title: const Text('Analytics'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Text(
                Formatters.monthYear(now),
                style: theme.textTheme.labelMedium?.copyWith(
                  color: AppColors.indigo,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
      body: finance.transactions.isEmpty
          ? const EmptyStateSvg(
              svgAsset: EmptyStateSvg.analyticsSvg,
              title: 'No spending data yet',
              subtitle:
                  'Add a few transactions or import bank SMS to see rich charts.',
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 100),
              children: [
                // Summary Strip
                Row(
                  children: [
                    Expanded(
                      child: _SummaryTile(
                        label: 'Income',
                        amount: totalIncome,
                        color: AppColors.emerald,
                        symbol: appState.currencySymbol,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _SummaryTile(
                        label: 'Expense',
                        amount: totalExpense,
                        color: AppColors.coral,
                        symbol: appState.currencySymbol,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _SummaryTile(
                        label: 'Savings',
                        amount: totalIncome - totalExpense,
                        color: AppColors.indigo,
                        symbol: appState.currencySymbol,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                // Category Donut Chart
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Spending by Category',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 14),
                        if (sortedCats.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 28),
                            child: Center(
                              child: Text('No expenses recorded this month.'),
                            ),
                          )
                        else
                          Column(
                            children: [
                              SizedBox(
                                height: 220,
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    PieChart(
                                      PieChartData(
                                        borderData: FlBorderData(show: false),
                                        sectionsSpace: 3,
                                        centerSpaceRadius: 62,
                                        pieTouchData: PieTouchData(
                                          touchCallback: (event, response) {
                                            setState(() {
                                              if (!event
                                                      .isInterestedForInteractions ||
                                                  response?.touchedSection ==
                                                      null) {
                                                _touchedPieIndex = -1;
                                                return;
                                              }
                                              _touchedPieIndex = response!
                                                  .touchedSection!
                                                  .touchedSectionIndex;
                                            });
                                          },
                                        ),
                                        sections: [
                                          for (int i = 0;
                                              i < sortedCats.length;
                                              i++)
                                            if (sortedCats[i].value > 0)
                                              _buildPieSection(
                                                finance.categoryById(
                                                    sortedCats[i].key),
                                                sortedCats[i].value,
                                                totalExpense,
                                                i == _touchedPieIndex,
                                              ),
                                        ],
                                      ),
                                    ),
                                    Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          _touchedPieIndex >= 0 &&
                                                  _touchedPieIndex <
                                                      sortedCats.length
                                              ? finance
                                                  .categoryById(sortedCats[
                                                          _touchedPieIndex]
                                                      .key)
                                                  .name
                                              : 'Total Spent',
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                            color: theme.colorScheme.onSurface
                                                .withValues(alpha: 0.6),
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          Formatters.compactCurrency(
                                            _touchedPieIndex >= 0 &&
                                                    _touchedPieIndex <
                                                        sortedCats.length
                                                ? sortedCats[_touchedPieIndex]
                                                    .value
                                                : totalExpense,
                                            symbol: appState.currencySymbol,
                                          ),
                                          style: const TextStyle(
                                            fontSize: 17,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 12,
                                runSpacing: 8,
                                children: [
                                  for (final entry in sortedCats.take(6))
                                    Builder(
                                      builder: (_) {
                                        final cat =
                                            finance.categoryById(entry.key);
                                        final pct = totalExpense > 0
                                            ? (entry.value / totalExpense * 100)
                                                .toStringAsFixed(0)
                                            : '0';
                                        return Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Container(
                                              width: 10,
                                              height: 10,
                                              decoration: BoxDecoration(
                                                color: Color(cat.colorValue),
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                            const SizedBox(width: 5),
                                            Text(
                                              '${cat.name} ($pct%)',
                                              style: theme.textTheme.bodySmall,
                                            ),
                                          ],
                                        );
                                      },
                                    ),
                                ],
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                // Bar Chart: Income vs Expense
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              'Income vs Expense',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const Spacer(),
                            SegmentedButton<bool>(
                              showSelectedIcon: false,
                              style: ButtonStyle(
                                visualDensity: VisualDensity.compact,
                                padding: WidgetStateProperty.all(
                                  const EdgeInsets.symmetric(horizontal: 10),
                                ),
                              ),
                              segments: const [
                                ButtonSegment(value: false, label: Text('7D')),
                                ButtonSegment(value: true, label: Text('6M')),
                              ],
                              selected: {_monthlyMode},
                              onSelectionChanged: (set) =>
                                  setState(() => _monthlyMode = set.first),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        SizedBox(
                          height: 210,
                          child: _buildComparisonBarChart(
                            finance,
                            appState.currencySymbol,
                            theme,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                // Top Merchants
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Top Merchants',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 10),
                        if (sortedMerchants.isEmpty)
                          const Text('No merchant data this month.')
                        else
                          for (int i = 0;
                              i < sortedMerchants.take(5).length;
                              i++) ...[
                            Builder(
                              builder: (_) {
                                final m = sortedMerchants[i];
                                final ratio = totalExpense > 0
                                    ? (m.value / totalExpense).clamp(0.0, 1.0)
                                    : 0.0;
                                return Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 7),
                                  child: Column(
                                    children: [
                                      Row(
                                        children: [
                                          CategoryIconBadge(
                                            iconKey: 'shopping_bag',
                                            colorValue: AppColors.indigo
                                                .toARGB32(),
                                            size: 36,
                                            iconSize: 18,
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Text(
                                              m.key,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                          Text(
                                            Formatters.currency(
                                              m.value,
                                              symbol: appState.currencySymbol,
                                              showDecimals: false,
                                            ),
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.coral,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: LinearProgressIndicator(
                                          value: ratio,
                                          minHeight: 5,
                                          backgroundColor: theme
                                              .colorScheme.onSurface
                                              .withValues(alpha: 0.08),
                                          color: AppColors.coral,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  PieChartSectionData _buildPieSection(
    dynamic category,
    double value,
    double total,
    bool isTouched,
  ) {
    final color = Color(category.colorValue as int);
    return PieChartSectionData(
      color: color,
      value: value,
      title: isTouched && total > 0
          ? '${(value / total * 100).toStringAsFixed(0)}%'
          : '',
      radius: isTouched ? 42 : 34,
      titleStyle: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w800,
        color: Colors.white,
      ),
    );
  }

  Widget _buildComparisonBarChart(
    FinanceProvider finance,
    String symbol,
    ThemeData theme,
  ) {
    final now = DateTime.now();
    final labels = <String>[];
    final incomes = <double>[];
    final expenses = <double>[];

    if (_monthlyMode) {
      const monthNames = [
        'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
      ];
      for (int i = 5; i >= 0; i--) {
        final d = DateTime(now.year, now.month - i, 1);
        labels.add(monthNames[d.month - 1]);
        incomes.add(finance.monthlyIncome(d));
        expenses.add(finance.monthlyExpense(d));
      }
    } else {
      const days = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
      for (int i = 6; i >= 0; i--) {
        final d = now.subtract(Duration(days: i));
        final key = Formatters.dayKey(d);
        labels.add(days[d.weekday - 1]);
        incomes.add(finance.transactions
            .where((t) =>
                t.type == TransactionType.income &&
                Formatters.dayKey(t.dateTime) == key)
            .fold(0.0, (s, t) => s + t.amount));
        expenses.add(finance.transactions
            .where((t) =>
                t.type == TransactionType.expense &&
                Formatters.dayKey(t.dateTime) == key)
            .fold(0.0, (s, t) => s + t.amount));
      }
    }

    double maxVal = 1000;
    for (final v in [...incomes, ...expenses]) {
      if (v > maxVal) maxVal = v;
    }

    return BarChart(
      BarChartData(
        maxY: maxVal * 1.2,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          getDrawingHorizontalLine: (_) => FlLine(
            color: theme.dividerColor.withValues(alpha: 0.4),
            strokeWidth: 1,
          ),
        ),
        borderData: FlBorderData(show: false),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipColor: (_) => AppColors.darkSurfaceElevated,
            tooltipBorderRadius: BorderRadius.circular(10),
            getTooltipItem: (group, groupIndex, rod, rodIndex) {
              final tag = rodIndex == 0 ? 'In' : 'Out';
              return BarTooltipItem(
                '$tag: ${Formatters.compactCurrency(rod.toY, symbol: symbol)}',
                const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              );
            },
          ),
        ),
        titlesData: FlTitlesData(
          topTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 44,
              getTitlesWidget: (val, meta) {
                if (val == 0) return const SizedBox.shrink();
                return SideTitleWidget(
                  meta: meta,
                  child: Text(
                    val >= 1000
                        ? '${(val / 1000).toStringAsFixed(0)}k'
                        : val.toStringAsFixed(0),
                    style: theme.textTheme.labelSmall?.copyWith(fontSize: 10),
                  ),
                );
              },
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (val, meta) {
                final idx = val.toInt();
                if (idx < 0 || idx >= labels.length) {
                  return const SizedBox.shrink();
                }
                return SideTitleWidget(
                  meta: meta,
                  child: Text(
                    labels[idx],
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        barGroups: [
          for (int i = 0; i < labels.length; i++)
            BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: incomes[i],
                  color: AppColors.emerald,
                  width: 9,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(6)),
                ),
                BarChartRodData(
                  toY: expenses[i],
                  color: AppColors.coral,
                  width: 9,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(6)),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _SummaryTile extends StatelessWidget {
  final String label;
  final double amount;
  final Color color;
  final String symbol;

  const _SummaryTile({
    required this.label,
    required this.amount,
    required this.color,
    required this.symbol,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            Formatters.compactCurrency(amount, symbol: symbol),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 13.5,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
