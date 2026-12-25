import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../models/transaction_model.dart';
import '../../providers/app_state_provider.dart';
import '../../providers/finance_provider.dart';
import '../../widgets/empty_state_svg.dart';
import '../../widgets/transaction_tile.dart';
import 'quick_entry_sheet.dart';
import 'transaction_detail_sheet.dart';

enum _TxFilter { all, income, expense, sms }

class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({super.key});

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  final _searchController = TextEditingController();
  _TxFilter _filter = _TxFilter.all;
  String? _selectedCategoryId;
  String? _selectedAccountId;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceProvider>();
    final appState = context.watch<AppStateProvider>();
    final theme = Theme.of(context);
    final query = _searchController.text.trim().toLowerCase();

    final filtered = finance.transactions.where((tx) {
      if (_filter == _TxFilter.income && tx.type != TransactionType.income) {
        return false;
      }
      if (_filter == _TxFilter.expense && tx.type != TransactionType.expense) {
        return false;
      }
      if (_filter == _TxFilter.sms && tx.source != TransactionSource.sms) {
        return false;
      }
      if (_selectedCategoryId != null && tx.categoryId != _selectedCategoryId) {
        return false;
      }
      if (_selectedAccountId != null && tx.accountId != _selectedAccountId) {
        return false;
      }
      if (query.isNotEmpty) {
        final catName = finance.categoryById(tx.categoryId).name.toLowerCase();
        final accName = finance.accountById(tx.accountId).name.toLowerCase();
        final bank = (tx.bankName ?? '').toLowerCase();
        final note = (tx.note ?? '').toLowerCase();
        return tx.merchant.toLowerCase().contains(query) ||
            catName.contains(query) ||
            accName.contains(query) ||
            bank.contains(query) ||
            note.contains(query);
      }
      return true;
    }).toList();

    // Group by day key
    final grouped = <String, List<TransactionModel>>{};
    for (final tx in filtered) {
      final key = Formatters.dayKey(tx.dateTime);
      grouped.putIfAbsent(key, () => []).add(tx);
    }
    final keys = grouped.keys.toList();

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 18,
        title: const Text('Transactions'),
        actions: [
          if (_selectedCategoryId != null || _selectedAccountId != null)
            TextButton(
              onPressed: () {
                setState(() {
                  _selectedCategoryId = null;
                  _selectedAccountId = null;
                });
              },
              child: const Text('Clear'),
            ),
          IconButton(
            tooltip: 'Filter by bank/category',
            icon: const Icon(Icons.tune_rounded),
            onPressed: () => _showAdvancedFilter(context, finance),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 10),
            child: TextField(
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Search merchant, bank, category...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: query.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded),
                        onPressed: () {
                          _searchController.clear();
                          setState(() {});
                        },
                      )
                    : null,
              ),
            ),
          ),
          SizedBox(
            height: 42,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              children: [
                _buildChip('All', _TxFilter.all),
                const SizedBox(width: 8),
                _buildChip('Expense', _TxFilter.expense),
                const SizedBox(width: 8),
                _buildChip('Income', _TxFilter.income),
                const SizedBox(width: 8),
                _buildChip('Bank SMS', _TxFilter.sms),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: filtered.isEmpty
                ? const EmptyStateSvg(
                    title: 'No matching transactions',
                    subtitle: 'Try adjusting your search or filter chips.',
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(18, 6, 18, 100),
                    itemCount: keys.length,
                    itemBuilder: (context, idx) {
                      final items = grouped[keys[idx]]!;
                      final date = items.first.dateTime;
                      final net = items.fold<double>(
                        0,
                        (sum, t) => sum +
                            (t.type == TransactionType.income
                                ? t.amount
                                : -t.amount),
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
                                  Formatters.dateHeader(date),
                                  style: theme.textTheme.labelLarge?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: theme.colorScheme.onSurface
                                        .withValues(alpha: 0.7),
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  Formatters.currency(
                                    net,
                                    symbol: appState.currencySymbol,
                                    showDecimals: false,
                                    showSign: true,
                                  ),
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: net >= 0
                                        ? AppColors.emerald
                                        : AppColors.coral,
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
                                  Dismissible(
                                    key: ValueKey(items[i].id),
                                    background: Container(
                                      color: AppColors.indigo,
                                      alignment: Alignment.centerLeft,
                                      padding: const EdgeInsets.only(left: 20),
                                      child: const Icon(Icons.edit_rounded,
                                          color: Colors.white),
                                    ),
                                    secondaryBackground: Container(
                                      color: AppColors.coral,
                                      alignment: Alignment.centerRight,
                                      padding: const EdgeInsets.only(right: 20),
                                      child: const Icon(Icons.delete_rounded,
                                          color: Colors.white),
                                    ),
                                    confirmDismiss: (direction) async {
                                      if (direction ==
                                          DismissDirection.startToEnd) {
                                        await QuickEntrySheet.show(
                                          context,
                                          existing: items[i],
                                        );
                                        return false;
                                      }
                                      return true;
                                    },
                                    onDismissed: (_) async {
                                      final removed = items[i];
                                      await finance
                                          .deleteTransaction(removed.id);
                                      if (!context.mounted) return;
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(
                                          content: Text(
                                              'Deleted "${removed.merchant}"'),
                                          action: SnackBarAction(
                                            label: 'Undo',
                                            onPressed: () =>
                                                finance.addTransaction(removed),
                                          ),
                                        ),
                                      );
                                    },
                                    child: TransactionTile(
                                      transaction: items[i],
                                      category: finance
                                          .categoryById(items[i].categoryId),
                                      account: finance
                                          .accountById(items[i].accountId),
                                      currencySymbol: appState.currencySymbol,
                                      showDecimals: appState.showDecimals,
                                      onTap: () => TransactionDetailSheet.show(
                                        context,
                                        items[i],
                                      ),
                                    ),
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
                          const SizedBox(height: 10),
                        ],
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildChip(String label, _TxFilter value) {
    final selected = _filter == value;
    return ChoiceChip(
      selected: selected,
      label: Text(label),
      selectedColor: AppColors.indigo,
      labelStyle: TextStyle(
        color: selected ? Colors.white : null,
        fontWeight: FontWeight.w600,
      ),
      onSelected: (_) => setState(() => _filter = value),
    );
  }

  void _showAdvancedFilter(BuildContext context, FinanceProvider finance) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Filter Transactions',
                    style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String?>(
                    initialValue: _selectedAccountId,
                    decoration:
                        const InputDecoration(labelText: 'Account / Bank'),
                    items: [
                      const DropdownMenuItem(
                        value: null,
                        child: Text('All Accounts'),
                      ),
                      ...finance.accounts.map(
                        (a) => DropdownMenuItem(
                          value: a.id,
                          child: Text(a.name),
                        ),
                      ),
                    ],
                    onChanged: (val) {
                      setModalState(() {});
                      setState(() => _selectedAccountId = val);
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String?>(
                    initialValue: _selectedCategoryId,
                    decoration: const InputDecoration(labelText: 'Category'),
                    items: [
                      const DropdownMenuItem(
                        value: null,
                        child: Text('All Categories'),
                      ),
                      ...finance.categories.map(
                        (c) => DropdownMenuItem(
                          value: c.id,
                          child: Text(c.name),
                        ),
                      ),
                    ],
                    onChanged: (val) {
                      setModalState(() {});
                      setState(() => _selectedCategoryId = val);
                    },
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Apply'),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
