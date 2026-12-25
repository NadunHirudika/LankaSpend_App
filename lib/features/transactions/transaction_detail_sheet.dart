import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../models/transaction_model.dart';
import '../../providers/app_state_provider.dart';
import '../../providers/finance_provider.dart';
import '../../widgets/category_icon.dart';
import '../../widgets/receipt_viewer.dart';
import 'quick_entry_sheet.dart';

class TransactionDetailSheet extends StatelessWidget {
  final TransactionModel transaction;

  const TransactionDetailSheet({super.key, required this.transaction});

  static Future<void> show(BuildContext context, TransactionModel tx) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => TransactionDetailSheet(transaction: tx),
    );
  }

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceProvider>();
    final appState = context.watch<AppStateProvider>();
    final theme = Theme.of(context);

    final category = finance.categoryById(transaction.categoryId);
    final account = finance.accountById(transaction.accountId);
    final isIncome = transaction.type == TransactionType.income;
    final accent = isIncome ? AppColors.emerald : AppColors.coral;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              CategoryIconBadge(
                iconKey: category.iconKey,
                colorValue: category.colorValue,
                size: 54,
                iconSize: 26,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      transaction.merchant,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${category.name} • ${account.name}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurface
                            .withValues(alpha: 0.62),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            '${isIncome ? '+' : '-'}${Formatters.currency(transaction.amount, symbol: appState.currencySymbol, showDecimals: appState.showDecimals)}',
            style: TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w800,
              color: accent,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 16),
          _DetailRow(
            label: 'Date & Time',
            value:
                '${Formatters.dateHeader(transaction.dateTime)}, ${Formatters.shortTime(transaction.dateTime)}',
          ),
          _DetailRow(
            label: 'Source',
            value: transaction.source == TransactionSource.sms
                ? 'Bank SMS (${transaction.bankName ?? 'Auto'})'
                : 'Manual Entry',
          ),
          if (transaction.cardLastFour != null)
            _DetailRow(
              label: 'Card / Account',
              value: 'Ending •••• ${transaction.cardLastFour}',
            ),
          if (transaction.note != null && transaction.note!.isNotEmpty)
            _DetailRow(label: 'Note', value: transaction.note!),
          if (transaction.rawSms != null && transaction.rawSms!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest
                    .withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Original SMS',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.sky,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    transaction.rawSms!,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
          if (transaction.receiptPath != null) ...[
            const SizedBox(height: 14),
            InkWell(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ReceiptViewerScreen(
                      imagePath: transaction.receiptPath!,
                      title: transaction.merchant,
                    ),
                  ),
                );
              },
              borderRadius: BorderRadius.circular(14),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.file(
                  File(transaction.receiptPath!),
                  height: 130,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    height: 60,
                    color: Colors.black26,
                    alignment: Alignment.center,
                    child: const Text('Tap to inspect receipt'),
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 18),
          if (transaction.needsReview) ...[
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () async {
                  await finance.approvePendingTransaction(transaction);
                  if (context.mounted) Navigator.pop(context);
                },
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.emerald,
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.check_circle_rounded),
                label: const Text('Approve SMS Transaction'),
              ),
            ),
            const SizedBox(height: 8),
          ],
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    QuickEntrySheet.show(context, existing: transaction);
                  },
                  icon: const Icon(Icons.edit_rounded, size: 18),
                  label: const Text('Edit'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    await finance.deleteTransaction(transaction.id);
                    if (context.mounted) Navigator.pop(context);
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
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 112,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.56),
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
