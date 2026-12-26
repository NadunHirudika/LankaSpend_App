import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/services/backup_service.dart';
import '../../core/services/biometric_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../providers/app_state_provider.dart';
import '../../providers/finance_provider.dart';
import '../accounts/account_editor_sheet.dart';
import 'sms_rules_screen.dart';
import 'sms_tester_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppStateProvider>();
    final finance = context.watch<FinanceProvider>();
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 18,
        title: const Text('Settings & SMS Lab'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 100),
        children: [
          _SectionLabel('Smart Bank SMS Auto-Tracker'),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.sms_rounded, color: AppColors.sky),
                  title: const Text('Auto-Track Bank SMS'),
                  subtitle: Text(
                    finance.hasSmsPermissions
                        ? 'Listening for Sri Lankan bank alerts locally'
                        : 'Requires Android SMS permissions',
                  ),
                  value: appState.smsAutoTrack,
                  onChanged: (enabled) async {
                    if (enabled) {
                      await finance.requestSmsPermissions(
                        currencySymbol: appState.currencySymbol,
                      );
                    } else {
                      await finance.stopSmsListener();
                    }
                    await appState.setSmsAutoTrack(enabled);
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.history_rounded,
                      color: AppColors.emerald),
                  title: const Text('Scan Past SMS Inbox'),
                  subtitle: const Text('Import unique bank alerts (30 / 90 days)'),
                  trailing: finance.isScanningSms
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.chevron_right_rounded),
                  onTap: finance.isScanningSms
                      ? null
                      : () => _showScanDialog(context, finance, appState),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.science_rounded,
                      color: AppColors.indigo),
                  title: const Text('SMS Parser Tester'),
                  subtitle: const Text(
                    'Paste any bank SMS to preview classification',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const SmsTesterScreen(),
                    ),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.rule_rounded,
                      color: AppColors.amber),
                  title: const Text('Custom Keyword & Merchant Rules'),
                  subtitle: Text(
                    '${finance.smsRules.length} custom rules configured',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const SmsRulesScreen(),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _SectionLabel('Appearance & Format'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.palette_rounded,
                      color: AppColors.indigo),
                  title: const Text('Theme'),
                  subtitle: Text(switch (appState.themeMode) {
                    ThemeMode.dark => 'Dark (Deep Slate)',
                    ThemeMode.light => 'Light',
                    ThemeMode.system => 'Follow System',
                  }),
                  trailing: SegmentedButton<ThemeMode>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: ThemeMode.dark,
                        icon: Icon(Icons.dark_mode_rounded, size: 16),
                      ),
                      ButtonSegment(
                        value: ThemeMode.light,
                        icon: Icon(Icons.light_mode_rounded, size: 16),
                      ),
                      ButtonSegment(
                        value: ThemeMode.system,
                        icon: Icon(Icons.brightness_auto_rounded, size: 16),
                      ),
                    ],
                    selected: {appState.themeMode},
                    onSelectionChanged: (set) =>
                        appState.setThemeMode(set.first),
                  ),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  secondary: const Icon(Icons.monetization_on_rounded,
                      color: AppColors.emerald),
                  title: const Text('Show Decimals (Rs. 12,500.00)'),
                  subtitle: Text(
                    'Symbol: ${appState.currencySymbol} (default LKR)',
                  ),
                  value: appState.showDecimals,
                  onChanged: (val) => appState.setCurrencyFormat(
                    symbol: appState.currencySymbol,
                    showDecimals: val,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _SectionLabel('Privacy & Security'),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.fingerprint_rounded,
                      color: AppColors.indigo),
                  title: const Text('Biometric Lock'),
                  subtitle: const Text('Fingerprint / Face unlock on open'),
                  value: appState.biometricEnabled,
                  onChanged: (val) async {
                    if (val) {
                      final avail =
                          await BiometricService.instance.isBiometricAvailable();
                      if (!avail) {
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Biometrics unavailable on this device. Set a PIN instead.',
                            ),
                          ),
                        );
                        return;
                      }
                      final ok = await BiometricService.instance.authenticate(
                        reason: 'Confirm biometric to enable app lock',
                      );
                      if (!ok) return;
                    }
                    await appState.setBiometricEnabled(val);
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading:
                      const Icon(Icons.pin_rounded, color: AppColors.amber),
                  title: Text(appState.hasPin ? 'Change / Remove PIN' : 'Set 4-Digit PIN'),
                  subtitle: Text(
                    appState.hasPin ? 'PIN protection enabled' : 'Optional offline lock',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _showPinDialog(context, appState),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _SectionLabel('Backup & Data (100% Offline)'),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(
                    Icons.cloud_done_outlined,
                    color: AppColors.emerald,
                  ),
                  title: const Text('Auto-Backup (Local)'),
                  subtitle: Text(
                    appState.lastBackupAt != null
                        ? 'Last backup: ${Formatters.fullDateTime(appState.lastBackupAt!)} (${appState.lastBackupKind}, ${appState.lastBackupCount} tx)'
                        : 'Never backed up yet',
                  ),
                  value: appState.autoBackupEnabled,
                  onChanged: (val) async {
                    finance.autoBackupEnabled = val;
                    await appState.setAutoBackupEnabled(val);
                    if (val) {
                      await finance.runAutoBackupNow();
                    }
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.backup_rounded,
                      color: AppColors.indigo),
                  title: const Text('Backup Now (Auto Snapshot)'),
                  subtitle: const Text('Save latest local snapshot immediately'),
                  onTap: () async {
                    final meta = await finance.runAutoBackupNow();
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          meta != null
                              ? 'Backed up ${meta.transactionCount} transactions at ${Formatters.fullDateTime(meta.timestamp)}.'
                              : 'Auto-backup failed.',
                        ),
                      ),
                    );
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.restore_rounded,
                      color: AppColors.amber),
                  title: const Text('Restore Latest Auto-Backup'),
                  subtitle: const Text('Recover data from on-device snapshot'),
                  onTap: () async {
                    try {
                      final count =
                          await BackupService.instance.restoreLatestAutoBackup();
                      if (!context.mounted) return;
                      if (count == null) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('No auto-backup snapshot found yet.'),
                          ),
                        );
                        return;
                      }
                      await finance.refreshAll();
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Restored $count transactions.'),
                        ),
                      );
                    } catch (e) {
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Restore failed: $e')),
                      );
                    }
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.account_balance_rounded,
                      color: AppColors.sky),
                  title: const Text('Add Bank / Card / Wallet'),
                  subtitle: Text(
                    '${finance.accounts.length} accounts configured',
                  ),
                  trailing: const Icon(Icons.add_rounded),
                  onTap: () => AccountEditorSheet.show(context),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.download_rounded,
                      color: AppColors.emerald),
                  title: const Text('Export JSON Backup'),
                  subtitle: const Text('Full database backup to share or save'),
                  onTap: () async {
                    try {
                      final meta =
                          await BackupService.instance.exportJsonBackup();
                      appState.applyBackupMetadata(meta);
                    } catch (e) {
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Export failed: $e')),
                      );
                    }
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.table_chart_rounded,
                      color: AppColors.sky),
                  title: const Text('Export Transactions CSV'),
                  subtitle: const Text('Spreadsheet-ready LKR ledger'),
                  onTap: () async {
                    try {
                      await BackupService.instance.exportCsvTransactions(
                        transactions: finance.transactions,
                        categories: finance.categories,
                        accounts: finance.accounts,
                      );
                    } catch (e) {
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('CSV export failed: $e')),
                      );
                    }
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.upload_file_rounded,
                      color: AppColors.indigo),
                  title: const Text('Import JSON Backup'),
                  subtitle: const Text('Restore data from a saved backup file'),
                  onTap: () async {
                    try {
                      final count =
                          await BackupService.instance.importJsonBackup();
                      if (count == null || !context.mounted) return;
                      await finance.refreshAll();
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Restored $count transactions.'),
                        ),
                      );
                    } catch (e) {
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Import failed: $e')),
                      );
                    }
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.auto_fix_high_rounded,
                      color: AppColors.indigo),
                  title: const Text('Load Demo Data'),
                  subtitle: const Text('Preview with sample Sri Lankan entries'),
                  onTap: () async {
                    await finance.resetDemoData();
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Demo data loaded.')),
                    );
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.delete_sweep_rounded,
                      color: AppColors.coral),
                  title: const Text('Clear All Data'),
                  subtitle: const Text('Return to clean empty start'),
                  onTap: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Clear All Data?'),
                        content: const Text(
                          'This deletes all transactions, budgets, goals, and custom accounts. Make sure you have a backup first.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: const Text('Cancel'),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.pop(ctx, true),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.coral,
                            ),
                            child: const Text('Clear'),
                          ),
                        ],
                      ),
                    );
                    if (confirm != true) return;
                    await finance.clearAllData();
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('All data cleared.')),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          Center(
            child: Text(
              'LankaSpend v1.0.0 • 100% On-Device SQLite\nNo cloud servers • Zero ads • Your SMS never leaves your phone',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.45),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showScanDialog(
    BuildContext context,
    FinanceProvider finance,
    AppStateProvider appState,
  ) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Scan Past SMS'),
        content: const Text(
          'Choose how far back to scan your Android SMS inbox for Sri Lankan bank alerts. Duplicates are skipped automatically.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton.tonal(
            onPressed: () async {
              Navigator.pop(ctx);
              await _runScan(context, finance, appState, 30);
            },
            child: const Text('Last 30 days'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await _runScan(context, finance, appState, 90);
            },
            child: const Text('Last 90 days'),
          ),
        ],
      ),
    );
  }

  Future<void> _runScan(
    BuildContext context,
    FinanceProvider finance,
    AppStateProvider appState,
    int days,
  ) async {
    final summary = await finance.scanPastSms(
      days: days,
      currencySymbol: appState.currencySymbol,
    );
    if (!context.mounted) return;
    final msg = summary.unsupportedPlatform
        ? 'Past SMS scanning is supported on Android devices.'
        : summary.permissionMissing
            ? 'READ_SMS permission is required.'
            : 'Scanned ${summary.totalScanned} messages • Imported ${summary.importedCount} • Duplicates ${summary.duplicateCount} • Ignored ${summary.ignoredCount}';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  void _showPinDialog(BuildContext context, AppStateProvider appState) {
    final ctrl = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(appState.hasPin ? 'Manage PIN' : 'Set 4-Digit PIN'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          maxLength: 6,
          obscureText: true,
          decoration: const InputDecoration(
            labelText: 'Enter 4–6 digit PIN',
          ),
        ),
        actions: [
          if (appState.hasPin)
            TextButton(
              onPressed: () async {
                await appState.clearPin();
                if (ctx.mounted) Navigator.pop(ctx);
              },
              style: TextButton.styleFrom(foregroundColor: AppColors.coral),
              child: const Text('Remove PIN'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final pin = ctrl.text.trim();
              if (pin.length < 4) return;
              await appState.setPin(pin);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.7,
          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.52),
        ),
      ),
    );
  }
}
