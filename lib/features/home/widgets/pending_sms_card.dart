import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../models/transaction_model.dart';

class PendingSmsCard extends StatelessWidget {
  final List<TransactionModel> pending;
  final String currencySymbol;
  final void Function(TransactionModel tx) onApprove;
  final void Function(TransactionModel tx) onEdit;
  final VoidCallback onApproveAll;

  const PendingSmsCard({
    super.key,
    required this.pending,
    required this.currencySymbol,
    required this.onApprove,
    required this.onEdit,
    required this.onApproveAll,
  });

  @override
  Widget build(BuildContext context) {
    if (pending.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final first = pending.first;
    final isIncome = first.type == TransactionType.income;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.amber.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppColors.amber.withValues(alpha: 0.38),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: AppColors.amber.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.sms_rounded,
                  color: AppColors.amber,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pending SMS Review (${pending.length})',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Auto-captured from bank SMS alerts',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurface
                            .withValues(alpha: 0.62),
                      ),
                    ),
                  ],
                ),
              ),
              if (pending.length > 1)
                TextButton(
                  onPressed: onApproveAll,
                  child: const Text(
                    'Approve all',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        first.merchant,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${first.bankName ?? 'Bank SMS'} • ${Formatters.currency(first.amount, symbol: currencySymbol, showDecimals: false)}',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: isIncome ? AppColors.emerald : AppColors.coral,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => onEdit(first),
                  tooltip: 'Edit category',
                  icon: const Icon(Icons.edit_rounded, size: 19),
                ),
                IconButton.filled(
                  onPressed: () => onApprove(first),
                  tooltip: 'Confirm',
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.emerald,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.check_rounded, size: 19),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
