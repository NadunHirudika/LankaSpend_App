import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../models/parsed_sms_result.dart';
import '../../models/transaction_model.dart';
import '../../providers/app_state_provider.dart';
import '../../providers/finance_provider.dart';

class SmsTesterScreen extends StatefulWidget {
  const SmsTesterScreen({super.key});

  @override
  State<SmsTesterScreen> createState() => _SmsTesterScreenState();
}

class _SmsTesterScreenState extends State<SmsTesterScreen> {
  final _senderCtrl = TextEditingController(text: 'COMBANK');
  final _bodyCtrl = TextEditingController(
    text:
        'POS purchase of LKR 4,850.00 at KEELLS SUPER RAJAGIRIYA on card ending 4821. Avl Bal: LKR 124,200.50.',
  );
  ParsedSmsResult? _result;

  static const _samples = [
    (
      'ComBank POS',
      'COMBANK',
      'POS purchase of LKR 4,850.00 at KEELLS SUPER RAJAGIRIYA on card ending 4821. Avl Bal: LKR 124,200.50.',
    ),
    (
      'Sampath Salary',
      'SAMPATH',
      'Your Sampath A/C ending 7719 credited with Rs. 245,000.00. Narration: MONTHLY SALARY.',
    ),
    (
      'FriMi PickMe',
      'FRIMI',
      'FriMi: LKR 1,350.00 paid to PICKME FOOD from wallet 3302.',
    ),
    (
      'HNB OTP (Ignored)',
      'HNB',
      'Your OTP for online transaction of LKR 12,000.00 is 482913. Do not share this code.',
    ),
    (
      'Promo (Ignored)',
      'NTB',
      'Exclusive offer! Enjoy 25% off at ODEL with your NTB card valid till 31 Dec. T&C apply.',
    ),
    (
      'Declined (Ignored)',
      'BOC',
      'Transaction of LKR 8,500.00 at DARAZ declined due to insufficient balance.',
    ),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _runTest());
  }

  @override
  void dispose() {
    _senderCtrl.dispose();
    _bodyCtrl.dispose();
    super.dispose();
  }

  void _runTest() {
    final finance = context.read<FinanceProvider>();
    final parsed = finance.parser.parse(
      sender: _senderCtrl.text,
      body: _bodyCtrl.text,
      customRules: finance.smsRules,
    );
    setState(() => _result = parsed);
  }

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceProvider>();
    final appState = context.watch<AppStateProvider>();
    final res = _result;

    return Scaffold(
      appBar: AppBar(title: const Text('SMS Parser Tester')),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          const Text(
            'Tap a Sri Lankan bank sample or paste your own SMS:',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _samples.map((s) {
              return ActionChip(
                label: Text(s.$1, style: const TextStyle(fontSize: 12)),
                onPressed: () {
                  _senderCtrl.text = s.$2;
                  _bodyCtrl.text = s.$3;
                  _runTest();
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _senderCtrl,
            decoration: const InputDecoration(
              labelText: 'Sender ID',
              hintText: 'e.g., COMBANK, SAMPATH, FRIMI, BOC',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _bodyCtrl,
            minLines: 3,
            maxLines: 5,
            decoration: const InputDecoration(
              labelText: 'SMS Body',
              hintText: 'Paste bank alert message here...',
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _runTest,
            icon: const Icon(Icons.play_arrow_rounded),
            label: const Text('Parse & Classify SMS'),
          ),
          const SizedBox(height: 20),
          if (res != null)
            Card(
              color: (res.isTransaction ? AppColors.emerald : AppColors.amber)
                  .withValues(alpha: 0.10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(
                  color: (res.isTransaction ? AppColors.emerald : AppColors.amber)
                      .withValues(alpha: 0.45),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          res.isTransaction
                              ? Icons.check_circle_rounded
                              : Icons.filter_alt_rounded,
                          color: res.isTransaction
                              ? AppColors.emerald
                              : AppColors.amber,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          res.isTransaction
                              ? 'Recognized Transaction'
                              : 'Ignored by Strict Filter',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(res.reason),
                    if (res.isTransaction) ...[
                      const Divider(height: 22),
                      _Row('Bank', res.bankName ?? 'Generic'),
                      _Row(
                        'Type',
                        res.type == TransactionType.income
                            ? 'Income (Credit)'
                            : 'Expense (Debit)',
                      ),
                      _Row(
                        'Amount',
                        Formatters.currency(
                          res.amount ?? 0,
                          symbol: appState.currencySymbol,
                        ),
                      ),
                      _Row('Merchant', res.merchant ?? '-'),
                      _Row(
                        'Category',
                        finance.categoryById(res.categoryId ?? 'cat_other').name,
                      ),
                      _Row('Card / A/C', res.cardLastFour ?? 'Not found'),
                      _Row(
                        'Confidence',
                        '${(res.confidence * 100).round()}%',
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
}

class _Row extends StatelessWidget {
  final String label;
  final String value;
  const _Row(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.6),
                  ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}
