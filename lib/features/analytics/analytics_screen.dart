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
import '../../widgets/transaction_tile.dart';
import '../transactions/transaction_detail_sheet.dart';

enum _AnalyticsRange { thisMonth, lastMonth, last30Days, allTime, custom }

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  int _touchedPieIndex = -1;
  bool _monthlyMode = true;
  _AnalyticsRange _rangePreset = _AnalyticsRange.thisMonth;
  DateTimeRange? _customRange;

  DateTimeRange _activeRange(List<TransactionModel> allTransactions) {
    final now = DateTime.now();
    final todayEnd = DateTime(now.year, now.month, now.day, 23, 59, 59, 999);

    return switch (_rangePreset) {
      _AnalyticsRange.thisMonth => DateTimeRange(
          start: DateTime(now.year, now.month, 1),
          end: todayEnd,
        ),
      _AnalyticsRange.lastMonth => DateTimeRange(
          start: DateTime(now.year, now.month - 1, 1),
          end: DateTime(now.year, now.month, 0, 23, 59, 59, 999),
        ),
      _AnalyticsRange.last30Days => DateTimeRange(
          start: DateTime(now.year, now.month, now.day)
              .subtract(const Duration(days: 29)),
          end: todayEnd,
        ),
      _AnalyticsRange.allTime => _computeAllTimeRange(allTransactions, now),
      _AnalyticsRange.custom => _customRange ??
          DateTimeRange(
            start: DateTime(now.year, now.month, 1),
            end: todayEnd,
          ),
    };
  }

  DateTimeRange _computeAllTimeRange(
    List<TransactionModel> txs,
    DateTime now,
  ) {
    final todayEnd = DateTime(now.year, now.month, now.day, 23, 59, 59, 999);
    if (txs.isEmpty) {
      return DateTimeRange(
        start: DateTime(now.year, now.month, 1),
        end: todayEnd,
      );
    }
    var earliest = txs.first.dateTime;
    var latest = txs.first.dateTime;
    for (final tx in txs) {
      if (tx.dateTime.isBefore(earliest)) earliest = tx.dateTime;
      if (tx.dateTime.isAfter(latest)) latest = tx.dateTime;
    }
    return DateTimeRange(
      start: DateTime(earliest.year, earliest.month, earliest.day),
      end: DateTime(latest.year, latest.month, latest.day, 23, 59, 59, 999),
    );
  }

  String _rangeLabel(DateTimeRange range) {
    final now = DateTime.now();
    return switch (_rangePreset) {
      _AnalyticsRange.thisMonth => Formatters.monthYear(now),
      _AnalyticsRange.lastMonth =>
        Formatters.monthYear(DateTime(now.year, now.month - 1, 1)),
      _AnalyticsRange.last30Days => 'Last 30 days',
      _AnalyticsRange.allTime => 'All time',
      _AnalyticsRange.custom =>
        '${Formatters.shortDate(range.start)} – ${Formatters.shortDate(range.end)}',
    };
  }

  Future<void> _pickCustomRange(DateTimeRange current) async {
    final now = DateTime.now();
    final initialStart = current.start.isBefore(DateTime(2015))
        ? DateTime(now.year, now.month, 1)
        : current.start;
    final maxDate = DateTime(now.year, now.month, now.day);
    final safeEnd = current.end.isAfter(maxDate) ? maxDate : current.end;
    final safeStart = initialStart.isAfter(safeEnd) ? safeEnd : initialStart;

    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2015),
      lastDate: maxDate,
      initialDateRange: DateTimeRange(start: safeStart, end: safeEnd),
      helpText: 'Select Analytics Date Range',
      saveText: 'Apply',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _rangePreset = _AnalyticsRange.custom;
      _customRange = DateTimeRange(
        start: DateTime(picked.start.year, picked.start.month, picked.start.day),
        end: DateTime(
          picked.end.year,
          picked.end.month,
          picked.end.day,
          23,
          59,
          59,
          999,
        ),
      );
      _touchedPieIndex = -1;
    });
  }

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceProvider>();
    final appState = context.watch<AppStateProvider>();
    final theme = Theme.of(context);
    final range = _activeRange(finance.transactions);

    final rangeTransactions = finance.transactions.where((t) {
      return !t.dateTime.isBefore(range.start) && !t.dateTime.isAfter(range.end);
    }).toList();

    final rangeExpenses = rangeTransactions
        .where((t) => t.type == TransactionType.expense)
        .toList();
    final rangeIncomes = rangeTransactions
        .where((t) => t.type == TransactionType.income)
        .toList();

    final totalExpense = rangeExpenses.fold<double>(0, (s, t) => s + t.amount);
    final totalIncome = rangeIncomes.fold<double>(0, (s, t) => s + t.amount);

    // Aggregate expenses by category & merchant inside the selected range
    final catTotals = <String, double>{};
    final merchantTotals = <String, double>{};
    for (final tx in rangeExpenses) {
      catTotals[tx.categoryId] = (catTotals[tx.categoryId] ?? 0) + tx.amount;
      merchantTotals[tx.merchant] =
          (merchantTotals[tx.merchant] ?? 0) + tx.amount;
    }

    final sortedCats = catTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final sortedMerchants = merchantTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final topMerchants = sortedMerchants.take(10).toList();

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 18,
        title: const Text('Analytics'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: ActionChip(
              avatar: const Icon(
                Icons.date_range_rounded,
                size: 16,
                color: AppColors.indigo,
              ),
              label: Text(
                _rangeLabel(range),
                style: const TextStyle(
                  color: AppColors.indigo,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
              backgroundColor: AppColors.indigo.withValues(alpha: 0.12),
              side: BorderSide(
                color: AppColors.indigo.withValues(alpha: 0.28),
              ),
              onPressed: () => _pickCustomRange(range),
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
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 100),
              children: [
                // Quick Date Range Preset Chips
                SizedBox(
                  height: 40,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      _rangeChip('This Month', _AnalyticsRange.thisMonth, range),
                      const SizedBox(width: 8),
                      _rangeChip('Last Month', _AnalyticsRange.lastMonth, range),
                      const SizedBox(width: 8),
                      _rangeChip('Last 30 Days', _AnalyticsRange.last30Days, range),
                      const SizedBox(width: 8),
                      _rangeChip('All Time', _AnalyticsRange.allTime, range),
                      const SizedBox(width: 8),
                      _rangeChip(
                        _rangePreset == _AnalyticsRange.custom
                            ? '${Formatters.shortDate(range.start)} – ${Formatters.shortDate(range.end)}'
                            : 'Custom Range',
                        _AnalyticsRange.custom,
                        range,
                        openPicker: true,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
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
                              child: Text('No expenses recorded in this period.'),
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
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final entry in sortedCats)
                                    Builder(
                                      builder: (_) {
                                        final cat =
                                            finance.categoryById(entry.key);
                                        final pct = totalExpense > 0
                                            ? (entry.value / totalExpense * 100)
                                                .toStringAsFixed(0)
                                            : '0';
                                        final catTxs = rangeExpenses
                                            .where((t) =>
                                                t.categoryId == entry.key)
                                            .toList()
                                          ..sort((a, b) =>
                                              b.dateTime.compareTo(a.dateTime));
                                        return Material(
                                          color: Color(cat.colorValue)
                                              .withValues(alpha: 0.12),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          child: InkWell(
                                            borderRadius:
                                                BorderRadius.circular(12),
                                            onTap: () => _showDrilldownSheet(
                                              context: context,
                                              title: cat.name,
                                              iconKey: cat.iconKey,
                                              colorValue: cat.colorValue,
                                              transactions: catTxs,
                                              rangeLabel: _rangeLabel(range),
                                              finance: finance,
                                              appState: appState,
                                            ),
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 9,
                                                vertical: 5,
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Container(
                                                    width: 9,
                                                    height: 9,
                                                    decoration: BoxDecoration(
                                                      color:
                                                          Color(cat.colorValue),
                                                      shape: BoxShape.circle,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 5),
                                                  Text(
                                                    '${cat.name} ($pct%)',
                                                    style: theme
                                                        .textTheme.bodySmall
                                                        ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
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
                            if (_rangePreset != _AnalyticsRange.custom)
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
                              )
                            else
                              Text(
                                'Selected range',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: AppColors.indigo,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        SizedBox(
                          height: 210,
                          child: _buildComparisonBarChart(
                            finance,
                            rangeTransactions,
                            range,
                            appState.currencySymbol,
                            theme,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                // Top 10 Merchants
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              'Top Merchants',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              'Top ${topMerchants.length}',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurface
                                    .withValues(alpha: 0.72),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        if (topMerchants.isEmpty)
                          const Text('No merchant data in this period.')
                        else
                          for (int i = 0; i < topMerchants.length; i++) ...[
                            Builder(
                              builder: (_) {
                                final m = topMerchants[i];
                                final ratio = totalExpense > 0
                                    ? (m.value / totalExpense).clamp(0.0, 1.0)
                                    : 0.0;
                                final mTxs = rangeExpenses
                                    .where((t) => t.merchant == m.key)
                                    .toList()
                                  ..sort((a, b) =>
                                      b.dateTime.compareTo(a.dateTime));
                                final firstCat = mTxs.isNotEmpty
                                    ? finance.categoryById(mTxs.first.categoryId)
                                    : null;
                                final badgeIcon =
                                    firstCat?.iconKey ?? 'shopping_bag';
                                final badgeColor = firstCat?.colorValue ??
                                    AppColors.indigo.toARGB32();
                                return InkWell(
                                  borderRadius: BorderRadius.circular(14),
                                  onTap: () => _showDrilldownSheet(
                                    context: context,
                                    title: m.key,
                                    iconKey: badgeIcon,
                                    colorValue: badgeColor,
                                    transactions: mTxs,
                                    rangeLabel: _rangeLabel(range),
                                    finance: finance,
                                    appState: appState,
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 7,
                                      horizontal: 4,
                                    ),
                                    child: Column(
                                      children: [
                                        Row(
                                          children: [
                                            SizedBox(
                                              width: 22,
                                              child: Text(
                                                '${i + 1}.',
                                                style: theme.textTheme.labelSmall
                                                    ?.copyWith(
                                                  fontWeight: FontWeight.w800,
                                                  color: theme
                                                      .colorScheme.onSurface
                                                      .withValues(alpha: 0.70),
                                                ),
                                              ),
                                            ),
                                            CategoryIconBadge(
                                              iconKey: badgeIcon,
                                              colorValue: badgeColor,
                                              size: 36,
                                              iconSize: 18,
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    m.key,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                  Text(
                                                    '${mTxs.length} ${mTxs.length == 1 ? 'transaction' : 'transactions'}',
                                                    style: theme
                                                        .textTheme.bodySmall
                                                        ?.copyWith(
                                                      fontSize: 11,
                                                    ),
                                                  ),
                                                ],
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
                                            const SizedBox(width: 2),
                                            Icon(
                                              Icons.chevron_right_rounded,
                                              size: 18,
                                              color: theme.colorScheme.onSurface
                                                  .withValues(alpha: 0.55),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        ClipRRect(
                                          borderRadius:
                                              BorderRadius.circular(8),
                                          child: LinearProgressIndicator(
                                            value: ratio,
                                            minHeight: 5,
                                            backgroundColor: theme
                                                .colorScheme.onSurface
                                                .withValues(alpha: 0.10),
                                            color: AppColors.coral,
                                          ),
                                        ),
                                      ],
                                    ),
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

  void _showDrilldownSheet({
    required BuildContext context,
    required String title,
    required String iconKey,
    required int colorValue,
    required List<TransactionModel> transactions,
    required String rangeLabel,
    required FinanceProvider finance,
    required AppStateProvider appState,
  }) {
    final total = transactions.fold<double>(0, (s, t) => s + t.amount);
    final grouped = <String, List<TransactionModel>>{};
    for (final tx in transactions) {
      final key = Formatters.dayKey(tx.dateTime);
      grouped.putIfAbsent(key, () => []).add(tx);
    }
    final keys = grouped.keys.toList();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.65,
          minChildSize: 0.4,
          maxChildSize: 0.92,
          builder: (_, scrollController) {
            return Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                  child: Row(
                    children: [
                      CategoryIconBadge(
                        iconKey: iconKey,
                        colorValue: colorValue,
                        size: 46,
                        iconSize: 22,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              '$rangeLabel • ${transactions.length} ${transactions.length == 1 ? 'transaction' : 'transactions'}',
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        Formatters.currency(
                          total,
                          symbol: appState.currencySymbol,
                          showDecimals: appState.showDecimals,
                        ),
                        style: const TextStyle(
                          color: AppColors.coral,
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: transactions.isEmpty
                      ? const Center(child: Text('No transactions found.'))
                      : ListView.builder(
                          controller: scrollController,
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                          itemCount: keys.length,
                          itemBuilder: (_, idx) {
                            final items = grouped[keys[idx]]!;
                            final dayTotal = items.fold<double>(
                              0,
                              (s, t) => s + t.amount,
                            );
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 8,
                                    horizontal: 4,
                                  ),
                                  child: Row(
                                    children: [
                                      Text(
                                        Formatters.dateHeader(
                                          items.first.dateTime,
                                        ),
                                        style: theme.textTheme.labelLarge
                                            ?.copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const Spacer(),
                                      Text(
                                        '-${Formatters.currency(dayTotal, symbol: appState.currencySymbol, showDecimals: false)}',
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.coral,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Card(
                                  clipBehavior: Clip.antiAlias,
                                  child: Column(
                                    children: [
                                      for (int i = 0; i < items.length; i++) ...[
                                        TransactionTile(
                                          transaction: items[i],
                                          category: finance.categoryById(
                                            items[i].categoryId,
                                          ),
                                          account: finance.accountById(
                                            items[i].accountId,
                                          ),
                                          currencySymbol:
                                              appState.currencySymbol,
                                          showDecimals: appState.showDecimals,
                                          onTap: () {
                                            Navigator.pop(ctx);
                                            TransactionDetailSheet.show(
                                              context,
                                              items[i],
                                            );
                                          },
                                        ),
                                        if (i < items.length - 1)
                                          const Divider(
                                            height: 1,
                                            indent: 72,
                                            endIndent: 14,
                                          ),
                                      ],
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 8),
                              ],
                            );
                          },
                        ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _rangeChip(
    String label,
    _AnalyticsRange preset,
    DateTimeRange activeRange, {
    bool openPicker = false,
  }) {
    final selected = _rangePreset == preset;
    return ChoiceChip(
      selected: selected,
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: selected ? Colors.white : null,
        ),
      ),
      selectedColor: AppColors.indigo,
      avatar: openPicker
          ? Icon(
              Icons.calendar_today_rounded,
              size: 14,
              color: selected ? Colors.white : AppColors.indigo,
            )
          : null,
      onSelected: (_) {
        if (openPicker) {
          _pickCustomRange(activeRange);
        } else {
          setState(() {
            _rangePreset = preset;
            _touchedPieIndex = -1;
          });
        }
      },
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
    List<TransactionModel> rangeTransactions,
    DateTimeRange range,
    String symbol,
    ThemeData theme,
  ) {
    final now = DateTime.now();
    final labels = <String>[];
    final incomes = <double>[];
    final expenses = <double>[];
    const monthNames = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];

    if (_rangePreset == _AnalyticsRange.custom) {
      final spanDays = range.end.difference(range.start).inDays + 1;
      if (spanDays <= 10) {
        // Daily bars inside short custom ranges
        for (int i = 0; i < spanDays; i++) {
          final d = range.start.add(Duration(days: i));
          final key = Formatters.dayKey(d);
          labels.add('${d.day}/${d.month}');
          incomes.add(rangeTransactions
              .where((t) =>
                  t.type == TransactionType.income &&
                  Formatters.dayKey(t.dateTime) == key)
              .fold(0.0, (s, t) => s + t.amount));
          expenses.add(rangeTransactions
              .where((t) =>
                  t.type == TransactionType.expense &&
                  Formatters.dayKey(t.dateTime) == key)
              .fold(0.0, (s, t) => s + t.amount));
        }
      } else if (spanDays <= 62) {
        // Weekly / 6-bucket split for medium ranges
        final bucketDays = (spanDays / 6).ceil();
        for (int b = 0; b < 6; b++) {
          final bStart = range.start.add(Duration(days: b * bucketDays));
          if (bStart.isAfter(range.end)) break;
          final rawEnd = bStart.add(Duration(days: bucketDays - 1));
          final bEnd = DateTime(
            (rawEnd.isAfter(range.end) ? range.end : rawEnd).year,
            (rawEnd.isAfter(range.end) ? range.end : rawEnd).month,
            (rawEnd.isAfter(range.end) ? range.end : rawEnd).day,
            23,
            59,
            59,
            999,
          );
          labels.add('${bStart.day}/${bStart.month}');
          incomes.add(rangeTransactions
              .where((t) =>
                  t.type == TransactionType.income &&
                  !t.dateTime.isBefore(bStart) &&
                  !t.dateTime.isAfter(bEnd))
              .fold(0.0, (s, t) => s + t.amount));
          expenses.add(rangeTransactions
              .where((t) =>
                  t.type == TransactionType.expense &&
                  !t.dateTime.isBefore(bStart) &&
                  !t.dateTime.isAfter(bEnd))
              .fold(0.0, (s, t) => s + t.amount));
        }
      } else {
        // Monthly bars for multi-month custom ranges
        var cursor = DateTime(range.start.year, range.start.month, 1);
        final lastMonth = DateTime(range.end.year, range.end.month, 1);
        final months = <DateTime>[];
        while (!cursor.isAfter(lastMonth) && months.length < 12) {
          months.add(cursor);
          cursor = DateTime(cursor.year, cursor.month + 1, 1);
        }
        for (final m in months) {
          final mKey = Formatters.monthKey(m);
          labels.add(monthNames[m.month - 1]);
          incomes.add(rangeTransactions
              .where((t) =>
                  t.type == TransactionType.income &&
                  Formatters.monthKey(t.dateTime) == mKey)
              .fold(0.0, (s, t) => s + t.amount));
          expenses.add(rangeTransactions
              .where((t) =>
                  t.type == TransactionType.expense &&
                  Formatters.monthKey(t.dateTime) == mKey)
              .fold(0.0, (s, t) => s + t.amount));
        }
      }
    } else if (_monthlyMode) {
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
                      fontSize: 10,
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
