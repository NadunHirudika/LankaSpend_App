import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../models/account_model.dart';
import '../../../widgets/category_icon.dart';

class WalletCarousel extends StatelessWidget {
  final List<AccountModel> accounts;
  final double Function(String accountId) balanceLookup;
  final String currencySymbol;
  final void Function(AccountModel account)? onTapAccount;
  final void Function(AccountModel account)? onLongPressAccount;
  final VoidCallback? onAddAccount;

  const WalletCarousel({
    super.key,
    required this.accounts,
    required this.balanceLookup,
    required this.currencySymbol,
    this.onTapAccount,
    this.onLongPressAccount,
    this.onAddAccount,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final showAddCard = onAddAccount != null;
    final totalItems = accounts.length + (showAddCard ? 1 : 0);

    return SizedBox(
      height: 116,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        itemCount: totalItems,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          if (showAddCard && index == accounts.length) {
            return Material(
              color: AppColors.indigo.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(20),
              child: InkWell(
                onTap: onAddAccount,
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  width: 128,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: AppColors.indigo.withValues(alpha: 0.35),
                      width: 1.2,
                    ),
                  ),
                  child: const Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.add_circle_outline_rounded,
                        color: AppColors.indigo,
                        size: 28,
                      ),
                      SizedBox(height: 6),
                      Text(
                        'Add Account',
                        style: TextStyle(
                          color: AppColors.indigo,
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }

          final acc = accounts[index];
          final color = Color(acc.colorValue);
          final balance = balanceLookup(acc.id);
          return Material(
            color: theme.cardTheme.color ?? theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(20),
            child: InkWell(
              onTap: onTapAccount != null ? () => onTapAccount!(acc) : null,
              onLongPress: onLongPressAccount != null
                  ? () => onLongPressAccount!(acc)
                  : null,
              borderRadius: BorderRadius.circular(20),
              child: Container(
                width: 158,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: color.withValues(alpha: 0.30),
                    width: 1.2,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            iconForKey(acc.iconKey),
                            color: color,
                            size: 18,
                          ),
                        ),
                        const Spacer(),
                        if (acc.lastFour != null)
                          Text(
                            '••${acc.lastFour}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurface
                                  .withValues(alpha: 0.52),
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          acc.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: 0.65),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          Formatters.currency(
                            balance,
                            symbol: currencySymbol,
                            showDecimals: false,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            fontSize: 15.5,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
