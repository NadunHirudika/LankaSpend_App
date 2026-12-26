import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/theme/app_colors.dart';
import '../../models/transaction_model.dart';
import '../../providers/app_state_provider.dart';
import '../../providers/finance_provider.dart';
import '../../widgets/category_icon.dart';
import '../accounts/account_editor_sheet.dart';

/// Quick manual entry bottom sheet with built-in calculator keypad and receipt attachment.
class QuickEntrySheet extends StatefulWidget {
  final TransactionModel? existing;

  const QuickEntrySheet({super.key, this.existing});

  static Future<void> show(BuildContext context, {TransactionModel? existing}) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => QuickEntrySheet(existing: existing),
    );
  }

  @override
  State<QuickEntrySheet> createState() => _QuickEntrySheetState();
}

class _QuickEntrySheetState extends State<QuickEntrySheet> {
  final _merchantController = TextEditingController();
  final _noteController = TextEditingController();
  final _picker = ImagePicker();
  final _uuid = const Uuid();

  static const String _addAccountSentinel = '__add_account__';

  late TransactionType _type;
  int _ddVersion = 0;
  late String _categoryId;
  late String _accountId;
  late DateTime _dateTime;
  String? _receiptPath;
  String _expr = '0';

  @override
  void initState() {
    super.initState();
    final finance = context.read<FinanceProvider>();
    final ex = widget.existing;
    if (ex != null) {
      _type = ex.type;
      _categoryId = ex.categoryId;
      _accountId = ex.accountId;
      _dateTime = ex.dateTime;
      _receiptPath = ex.receiptPath;
      _merchantController.text = ex.merchant;
      _noteController.text = ex.note ?? '';
      _expr = ex.amount % 1 == 0
          ? ex.amount.toStringAsFixed(0)
          : ex.amount.toStringAsFixed(2);
    } else {
      _type = TransactionType.expense;
      _categoryId = 'cat_food';
      _accountId = finance.accounts.isNotEmpty
          ? finance.accounts.first.id
          : 'acc_cash';
      _dateTime = DateTime.now();
    }
  }

  @override
  void dispose() {
    _merchantController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  double _evaluateExpr(String input) {
    final cleaned = input.replaceAll('×', '*').replaceAll('÷', '/').trim();
    if (cleaned.isEmpty) return 0;

    // Simple left-to-right arithmetic evaluator with + - * / precedence
    final tokens = <String>[];
    final buffer = StringBuffer();
    for (int i = 0; i < cleaned.length; i++) {
      final ch = cleaned[i];
      if ('+-*/'.contains(ch)) {
        if (buffer.isNotEmpty) {
          tokens.add(buffer.toString());
          buffer.clear();
        }
        tokens.add(ch);
      } else {
        buffer.write(ch);
      }
    }
    if (buffer.isNotEmpty) tokens.add(buffer.toString());
    if (tokens.isEmpty) return 0;

    // Pass 1: * and /
    final pass1 = <String>[];
    int idx = 0;
    while (idx < tokens.length) {
      final tok = tokens[idx];
      if ((tok == '*' || tok == '/') &&
          pass1.isNotEmpty &&
          idx + 1 < tokens.length) {
        final left = double.tryParse(pass1.removeLast()) ?? 0;
        final right = double.tryParse(tokens[idx + 1]) ?? 0;
        final res = tok == '*' ? left * right : (right == 0 ? 0 : left / right);
        pass1.add(res.toString());
        idx += 2;
      } else {
        pass1.add(tok);
        idx++;
      }
    }

    // Pass 2: + and -
    double total = double.tryParse(pass1.first) ?? 0;
    for (int i = 1; i + 1 < pass1.length; i += 2) {
      final op = pass1[i];
      final rhs = double.tryParse(pass1[i + 1]) ?? 0;
      if (op == '+') total += rhs;
      if (op == '-') total -= rhs;
    }
    return total.isFinite ? total.clamp(0.0, 999999999.0) : 0;
  }

  void _onKey(String key) {
    HapticFeedback.lightImpact();
    setState(() {
      if (key == 'C') {
        _expr = '0';
        return;
      }
      if (key == '⌫') {
        if (_expr.length <= 1) {
          _expr = '0';
        } else {
          _expr = _expr.substring(0, _expr.length - 1);
        }
        return;
      }
      if (key == '=') {
        final val = _evaluateExpr(_expr);
        _expr = val % 1 == 0 ? val.toStringAsFixed(0) : val.toStringAsFixed(2);
        return;
      }
      if ('+-×÷'.contains(key)) {
        if ('+-×÷'.contains(_expr[_expr.length - 1])) {
          _expr = _expr.substring(0, _expr.length - 1) + key;
        } else {
          _expr += key;
        }
        return;
      }
      if (key == '.') {
        final lastOp = _expr.lastIndexOf(RegExp(r'[+\-×÷]'));
        final segment = lastOp == -1 ? _expr : _expr.substring(lastOp + 1);
        if (segment.contains('.')) return;
        _expr += '.';
        return;
      }
      if (_expr == '0') {
        _expr = key;
      } else {
        _expr += key;
      }
    });
  }

  Future<void> _pickReceipt(ImageSource source) async {
    try {
      final file = await _picker.pickImage(source: source, imageQuality: 78);
      if (file != null && mounted) {
        setState(() => _receiptPath = file.path);
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not access camera/gallery.')),
      );
    }
  }

  Future<void> _save() async {
    final amount = _evaluateExpr(_expr);
    if (amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter an amount greater than 0.')),
      );
      return;
    }

    final finance = context.read<FinanceProvider>();
    final catName = finance.categoryById(_categoryId).name;
    final merchant = _merchantController.text.trim().isNotEmpty
        ? _merchantController.text.trim()
        : catName;

    final tx = TransactionModel(
      id: widget.existing?.id ?? _uuid.v4(),
      type: _type,
      amount: amount,
      merchant: merchant,
      note: _noteController.text.trim().isEmpty
          ? null
          : _noteController.text.trim(),
      categoryId: _categoryId,
      accountId: _accountId,
      dateTime: _dateTime,
      source: widget.existing?.source ?? TransactionSource.manual,
      bankName: widget.existing?.bankName,
      cardLastFour: widget.existing?.cardLastFour,
      rawSms: widget.existing?.rawSms,
      smsHash: widget.existing?.smsHash,
      receiptPath: _receiptPath,
      needsReview: false,
    );

    if (widget.existing != null) {
      await finance.updateTransaction(tx);
    } else {
      await finance.addTransaction(tx);
    }

    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceProvider>();
    final appState = context.watch<AppStateProvider>();
    final theme = Theme.of(context);
    final isIncome = _type == TransactionType.income;
    final accent = isIncome ? AppColors.emerald : AppColors.coral;

    final categories = finance.categories
        .where((c) => c.type == 'both' || c.type == _type.name)
        .toList();

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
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
            const SizedBox(height: 14),
            // Type toggle
            Row(
              children: [
                Expanded(
                  child: SegmentedButton<TransactionType>(
                    segments: const [
                      ButtonSegment(
                        value: TransactionType.expense,
                        label: Text('Expense'),
                        icon: Icon(Icons.north_east_rounded, size: 17),
                      ),
                      ButtonSegment(
                        value: TransactionType.income,
                        label: Text('Income'),
                        icon: Icon(Icons.south_west_rounded, size: 17),
                      ),
                    ],
                    selected: {_type},
                    onSelectionChanged: (set) {
                      setState(() {
                        _type = set.first;
                        final valid = finance.categories
                            .where(
                                (c) => c.type == 'both' || c.type == _type.name)
                            .toList();
                        if (valid.isNotEmpty &&
                            !valid.any((c) => c.id == _categoryId)) {
                          _categoryId = valid.first.id;
                        }
                      });
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Amount display
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: accent.withValues(alpha: 0.35)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    appState.currencySymbol,
                    style: TextStyle(
                      color: accent,
                      fontWeight: FontWeight.w700,
                      fontSize: 18,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _expr,
                      textAlign: TextAlign.right,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: accent,
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            // Merchant & note
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _merchantController,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      hintText: 'Merchant or title',
                      prefixIcon: Icon(Icons.storefront_rounded, size: 19),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  tooltip: 'Attach receipt photo',
                  onPressed: () {
                    showModalBottomSheet<void>(
                      context: context,
                      builder: (ctx) => SafeArea(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ListTile(
                              leading: const Icon(Icons.camera_alt_rounded),
                              title: const Text('Take receipt photo'),
                              onTap: () {
                                Navigator.pop(ctx);
                                _pickReceipt(ImageSource.camera);
                              },
                            ),
                            ListTile(
                              leading: const Icon(Icons.photo_library_rounded),
                              title: const Text('Choose from gallery'),
                              onTap: () {
                                Navigator.pop(ctx);
                                _pickReceipt(ImageSource.gallery);
                              },
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                  icon: Icon(
                    _receiptPath != null
                        ? Icons.check_circle_rounded
                        : Icons.receipt_long_rounded,
                    color: _receiptPath != null ? AppColors.emerald : null,
                  ),
                ),
              ],
            ),
            if (_receiptPath != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.file(
                      File(_receiptPath!),
                      width: 40,
                      height: 40,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) =>
                          const Icon(Icons.receipt_rounded),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Receipt attached',
                      style:
                          TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ),
                  TextButton(
                    onPressed: () => setState(() => _receiptPath = null),
                    child: const Text('Remove'),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            // Account & Date pickers
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    key: ValueKey('acc_dd_${_ddVersion}_$_accountId'),
                    initialValue: finance.accounts.any((a) => a.id == _accountId)
                        ? _accountId
                        : (finance.accounts.isNotEmpty
                            ? finance.accounts.first.id
                            : null),
                    decoration: const InputDecoration(
                      labelText: 'Account',
                      isDense: true,
                      contentPadding:
                          EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                    items: [
                      ...finance.accounts.map(
                        (a) => DropdownMenuItem(
                          value: a.id,
                          child: Text(a.name, overflow: TextOverflow.ellipsis),
                        ),
                      ),
                      const DropdownMenuItem(
                        value: _addAccountSentinel,
                        child: Row(
                          children: [
                            Icon(
                              Icons.add_circle_outline_rounded,
                              size: 18,
                              color: AppColors.indigo,
                            ),
                            SizedBox(width: 6),
                            Text(
                              'Add Account',
                              style: TextStyle(
                                color: AppColors.indigo,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    onChanged: (val) async {
                      if (val == null) return;
                      if (val == _addAccountSentinel) {
                        final created = await AccountEditorSheet.show(context);
                        if (!mounted) return;
                        setState(() {
                          _ddVersion++;
                          if (created != null) {
                            _accountId = created.id;
                          }
                        });
                        return;
                      }
                      setState(() => _accountId = val);
                    },
                  ),
                ),
                const SizedBox(width: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _dateTime,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now().add(const Duration(days: 30)),
                    );
                    if (picked != null) {
                      setState(() {
                        _dateTime = DateTime(
                          picked.year,
                          picked.month,
                          picked.day,
                          _dateTime.hour,
                          _dateTime.minute,
                        );
                      });
                    }
                  },
                  icon: const Icon(Icons.calendar_today_rounded, size: 16),
                  label: Text('${_dateTime.day}/${_dateTime.month}'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Horizontal category chips
            SizedBox(
              height: 46,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: categories.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, idx) {
                  final cat = categories[idx];
                  final selected = cat.id == _categoryId;
                  final cColor = Color(cat.colorValue);
                  return ChoiceChip(
                    selected: selected,
                    onSelected: (_) => setState(() => _categoryId = cat.id),
                    avatar: Icon(
                      iconForKey(cat.iconKey),
                      size: 16,
                      color: selected ? Colors.white : cColor,
                    ),
                    selectedColor: cColor,
                    label: Text(
                      cat.name,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: selected ? Colors.white : null,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            // Calculator Keypad
            _CalculatorKeypad(
              onKey: _onKey,
              accent: accent,
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton.icon(
                onPressed: _save,
                style: FilledButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                icon: const Icon(Icons.check_rounded),
                label: Text(
                  widget.existing != null ? 'Update Transaction' : 'Save Transaction',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15.5,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CalculatorKeypad extends StatelessWidget {
  final void Function(String key) onKey;
  final Color accent;

  const _CalculatorKeypad({required this.onKey, required this.accent});

  static const _rows = [
    ['7', '8', '9', '÷'],
    ['4', '5', '6', '×'],
    ['1', '2', '3', '-'],
    ['C', '0', '.', '+'],
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        for (final row in _rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                for (final key in row)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Material(
                        color: '÷×-+C'.contains(key)
                            ? accent.withValues(alpha: 0.14)
                            : theme.colorScheme.surfaceContainerHighest
                                .withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(12),
                        child: InkWell(
                          onTap: () => onKey(key),
                          borderRadius: BorderRadius.circular(12),
                          child: SizedBox(
                            height: 44,
                            child: Center(
                              child: Text(
                                key,
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: '÷×-+C'.contains(key) ? accent : null,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        Row(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Material(
                  color: theme.colorScheme.surfaceContainerHighest
                      .withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    onTap: () => onKey('⌫'),
                    borderRadius: BorderRadius.circular(12),
                    child: const SizedBox(
                      height: 40,
                      child: Icon(Icons.backspace_outlined, size: 19),
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Material(
                  color: AppColors.indigo.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    onTap: () => onKey('='),
                    borderRadius: BorderRadius.circular(12),
                    child: const SizedBox(
                      height: 40,
                      child: Center(
                        child: Text(
                          '=',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: AppColors.indigo,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
