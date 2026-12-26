import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/constants/default_data.dart';
import '../../core/theme/app_colors.dart';
import '../../models/account_model.dart';
import '../../providers/finance_provider.dart';

/// Modal bottom sheet to add or edit an account/wallet/bank/card.
/// Returns the saved [AccountModel], or null if dismissed.
class AccountEditorSheet extends StatefulWidget {
  final AccountModel? existing;

  const AccountEditorSheet({super.key, this.existing});

  static Future<AccountModel?> show(
    BuildContext context, {
    AccountModel? existing,
  }) {
    return showModalBottomSheet<AccountModel>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => AccountEditorSheet(existing: existing),
    );
  }

  @override
  State<AccountEditorSheet> createState() => _AccountEditorSheetState();
}

class _AccountEditorSheetState extends State<AccountEditorSheet> {
  final _nameCtrl = TextEditingController();
  final _lastFourCtrl = TextEditingController();
  final _senderTagCtrl = TextEditingController();
  final _balanceCtrl = TextEditingController();
  final _uuid = const Uuid();

  static const _palette = [
    0xFF2563EB,
    0xFFF97316,
    0xFF10B981,
    0xFF6366F1,
    0xFFEC4899,
    0xFF0EA5E9,
    0xFFEAB308,
    0xFF64748B,
  ];

  late AccountType _type;
  late int _colorValue;
  late String _iconKey;
  String? _bankKey;

  @override
  void initState() {
    super.initState();
    final ex = widget.existing;
    if (ex != null) {
      _nameCtrl.text = ex.name;
      _lastFourCtrl.text = ex.lastFour ?? '';
      _senderTagCtrl.text = ex.smsSenderTag ?? '';
      _balanceCtrl.text = ex.initialBalance == 0
          ? ''
          : ex.initialBalance.toStringAsFixed(0);
      _type = ex.type;
      _colorValue = ex.colorValue;
      _iconKey = ex.iconKey;
      _bankKey = ex.bankKey;
    } else {
      _type = AccountType.bank;
      _colorValue = _palette.first;
      _iconKey = 'account_balance';
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _lastFourCtrl.dispose();
    _senderTagCtrl.dispose();
    _balanceCtrl.dispose();
    super.dispose();
  }

  String _iconForType(AccountType type) {
    return switch (type) {
      AccountType.cash => 'payments',
      AccountType.bank => 'account_balance',
      AccountType.wallet => 'account_balance_wallet',
      AccountType.card => 'credit_card',
      AccountType.other => 'account_balance_wallet',
    };
  }

  void _applyTemplate(AccountModel tpl) {
    setState(() {
      _nameCtrl.text = tpl.name;
      _type = tpl.type;
      _colorValue = tpl.colorValue;
      _iconKey = tpl.iconKey;
      _bankKey = tpl.bankKey;
      _senderTagCtrl.text = tpl.smsSenderTag ?? '';
    });
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter an account name.')),
      );
      return;
    }

    final lastFourRaw = _lastFourCtrl.text.trim();
    final lastFour = lastFourRaw.isEmpty ? null : lastFourRaw;
    final senderTagRaw = _senderTagCtrl.text.trim();
    final senderTag = senderTagRaw.isEmpty ? null : senderTagRaw.toUpperCase();
    final opening =
        double.tryParse(_balanceCtrl.text.replaceAll(',', '').trim()) ?? 0.0;

    final account = AccountModel(
      id: widget.existing?.id ?? 'acc_${_uuid.v4().substring(0, 8)}',
      name: name,
      type: _type,
      initialBalance: opening,
      lastFour: lastFour,
      bankKey: _bankKey ?? senderTag?.toLowerCase(),
      smsSenderTag: senderTag,
      colorValue: _colorValue,
      iconKey: _iconKey,
      isDefault: widget.existing?.isDefault ?? false,
    );

    await context.read<FinanceProvider>().saveAccount(account);
    if (mounted) Navigator.pop(context, account);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isStarter = widget.existing?.id == DefaultData.cashAccountId ||
        widget.existing?.id == DefaultData.unassignedAccountId;

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 12,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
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
            const SizedBox(height: 16),
            Text(
              widget.existing != null ? 'Edit Account' : 'Add Account',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            if (widget.existing == null) ...[
              const SizedBox(height: 10),
              Text(
                'Quick-select Sri Lankan bank or wallet:',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 7,
                runSpacing: 7,
                children: DefaultData.quickBankTemplates.map((tpl) {
                  final color = Color(tpl.colorValue);
                  return ActionChip(
                    avatar: CircleAvatar(
                      backgroundColor: color,
                      radius: 6,
                    ),
                    label: Text(
                      tpl.name,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    onPressed: () => _applyTemplate(tpl),
                  );
                }).toList(),
              ),
            ],
            const SizedBox(height: 14),
            TextField(
              controller: _nameCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Account Name *',
                hintText: 'e.g., ComBank Savings, HNB Credit',
                prefixIcon: Icon(Icons.account_balance_rounded, size: 19),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<AccountType>(
              initialValue: _type,
              decoration: const InputDecoration(
                labelText: 'Account Type',
                prefixIcon: Icon(Icons.category_rounded, size: 19),
              ),
              items: const [
                DropdownMenuItem(value: AccountType.bank, child: Text('Bank')),
                DropdownMenuItem(value: AccountType.card, child: Text('Card')),
                DropdownMenuItem(
                    value: AccountType.wallet, child: Text('Wallet')),
                DropdownMenuItem(value: AccountType.cash, child: Text('Cash')),
                DropdownMenuItem(
                    value: AccountType.other, child: Text('Other')),
              ],
              onChanged: (val) {
                if (val != null) {
                  setState(() {
                    _type = val;
                    _iconKey = _iconForType(val);
                  });
                }
              },
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _lastFourCtrl,
                    keyboardType: TextInputType.number,
                    maxLength: 4,
                    decoration: const InputDecoration(
                      labelText: 'Last 4 Digits',
                      hintText: 'e.g., 4821',
                      counterText: '',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _senderTagCtrl,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                      labelText: 'SMS Sender Tag',
                      hintText: 'e.g., COMBANK',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _balanceCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Opening Balance (LKR, optional)',
                hintText: '0',
                prefixIcon: Icon(Icons.payments_rounded, size: 19),
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: _palette.map((c) {
                final selected = c == _colorValue;
                return GestureDetector(
                  onTap: () => setState(() => _colorValue = c),
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: Color(c),
                      shape: BoxShape.circle,
                      border: selected
                          ? Border.all(
                              color: theme.colorScheme.onSurface,
                              width: 3,
                            )
                          : null,
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                if (widget.existing != null && !isStarter) ...[
                  OutlinedButton.icon(
                    onPressed: () async {
                      await context
                          .read<FinanceProvider>()
                          .deleteAccount(widget.existing!.id);
                      if (context.mounted) Navigator.pop(context);
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.coral,
                      side: const BorderSide(color: AppColors.coral),
                    ),
                    icon: const Icon(Icons.delete_outline_rounded, size: 18),
                    label: const Text('Delete'),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _save,
                    icon: const Icon(Icons.check_rounded),
                    label: Text(
                      widget.existing != null ? 'Update Account' : 'Save Account',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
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
