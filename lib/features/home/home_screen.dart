import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../providers/app_state_provider.dart';
import '../../providers/finance_provider.dart';
import '../../widgets/empty_state_svg.dart';
import '../../widgets/transaction_tile.dart';
import '../accounts/account_editor_sheet.dart';
import '../transactions/quick_entry_sheet.dart';
import '../transactions/transaction_detail_sheet.dart';
import 'widgets/balance_hero_card.dart';
import 'widgets/pending_sms_card.dart';
import 'widgets/wallet_carousel.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppStateProvider>();
    final finance = context.watch<FinanceProvider>();
    final theme = Theme.of(context);

    final recent = finance.transactions.take(8).toList();
    final pending = finance.pendingSmsReviews;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 18,
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.indigo, AppColors.emerald],
                ),
                borderRadius: BorderRadius.circular(11),
              ),
              child: const Center(
                child: Text(
                  'L',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 18,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            const Text('LankaSpend'),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Toggle theme',
            onPressed: () {
              final next = theme.brightness == Brightness.dark
                  ? ThemeMode.light
                  : ThemeMode.dark;
              appState.setThemeMode(next);
            },
            icon: Icon(
              theme.brightness == Brightness.dark
                  ? Icons.light_mode_rounded
                  : Icons.dark_mode_rounded,
            ),
          ),
          IconButton(
            tooltip: 'Scan Bank SMS',
            onPressed: finance.isScanningSms
                ? null
                : () async {
                    final summary = await finance.scanPastSms(
                      days: 30,
                      currencySymbol: appState.currencySymbol,
                    );
                    if (!context.mounted) return;
                    final msg = summary.unsupportedPlatform
                        ? 'SMS inbox scan runs on Android phones. Try the SMS Parser Tester in Settings!'
                        : summary.permissionMissing
                            ? 'SMS permission denied. Grant permission to auto-track bank alerts.'
                            : 'Scanned ${summary.totalScanned} SMS • Added ${summary.importedCount} new (${summary.duplicateCount} duplicates skipped).';
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(msg)),
                    );
                  },
            icon: finance.isScanningSms
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.sync_rounded),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: finance.refreshAll,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          padding: const EdgeInsets.only(bottom: 100),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
              child: BalanceHeroCard(
                totalBalance: finance.totalBalance,
                monthlyIncome: finance.monthlyIncome(),
                monthlyExpense: finance.monthlyExpense(),
                safeToSpendToday: finance.safeToSpendToday,
                currencySymbol: appState.currencySymbol,
                showDecimals: appState.showDecimals,
                onQuickAdd: () => QuickEntrySheet.show(context),
              ),
            ),
            const SizedBox(height: 22),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Row(
                children: [
                  Text(
                    'Accounts & Wallets',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${finance.accounts.length} active',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color:
                          theme.colorScheme.onSurface.withValues(alpha: 0.55),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            WalletCarousel(
              accounts: finance.accounts,
              balanceLookup: finance.balanceForAccount,
              currencySymbol: appState.currencySymbol,
              onTapAccount: (_) => appState.setNavIndex(1),
              onLongPressAccount: (acc) =>
                  AccountEditorSheet.show(context, existing: acc),
              onAddAccount: () => AccountEditorSheet.show(context),
            ),
            if (pending.isNotEmpty) ...[
              const SizedBox(height: 20),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: PendingSmsCard(
                  pending: pending,
                  currencySymbol: appState.currencySymbol,
                  onApprove: (tx) => finance.approvePendingTransaction(tx),
                  onEdit: (tx) => TransactionDetailSheet.show(context, tx),
                  onApproveAll: () async {
                    for (final tx in List.of(pending)) {
                      await finance.approvePendingTransaction(tx);
                    }
                  },
                ),
              ),
            ],
            const SizedBox(height: 22),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Row(
                children: [
                  Text(
                    'Recent Activity',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => appState.setNavIndex(1),
                    child: const Text('See all'),
                  ),
                ],
              ),
            ),
            if (recent.isEmpty)
              EmptyStateSvg(
                svgAsset: EmptyStateSvg.smsShieldSvg,
                title: 'Start clean with zero clutter',
                subtitle:
                    'Scan your Sri Lankan bank SMS inbox to auto-log transactions, or add cash expenses with +.',
                action: Column(
                  children: [
                    FilledButton.icon(
                      onPressed: finance.isScanningSms
                          ? null
                          : () async {
                              final summary = await finance.scanPastSms(
                                days: 90,
                                currencySymbol: appState.currencySymbol,
                              );
                              if (!context.mounted) return;
                              final msg = summary.unsupportedPlatform
                                  ? 'SMS inbox scan runs on Android phones. Try the SMS Parser Tester in SMS Lab!'
                                  : summary.permissionMissing
                                      ? 'SMS permission denied. Grant permission to auto-track bank alerts.'
                                      : 'Scanned ${summary.totalScanned} SMS • Added ${summary.importedCount} new (${summary.duplicateCount} duplicates skipped).';
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(msg)),
                              );
                            },
                      icon: finance.isScanningSms
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.sms_rounded, size: 18),
                      label: const Text('Scan SMS Now'),
                    ),
                    const SizedBox(height: 6),
                    TextButton(
                      onPressed: () async {
                        await finance.resetDemoData();
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Loaded sample Sri Lankan demo data.'),
                          ),
                        );
                      },
                      child: const Text(
                        'Try with Demo Data',
                        style: TextStyle(fontSize: 12.5),
                      ),
                    ),
                  ],
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Card(
                  child: Column(
                    children: [
                      for (int i = 0; i < recent.length; i++) ...[
                        TransactionTile(
                          transaction: recent[i],
                          category: finance.categoryById(recent[i].categoryId),
                          account: finance.accountById(recent[i].accountId),
                          currencySymbol: appState.currencySymbol,
                          showDecimals: appState.showDecimals,
                          onTap: () =>
                              TransactionDetailSheet.show(context, recent[i]),
                        ),
                        if (i < recent.length - 1)
                          const Divider(height: 1, indent: 72, endIndent: 14),
                      ],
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
