enum TransactionType { income, expense }

enum TransactionSource { manual, sms }

class TransactionModel {
  final String id;
  final TransactionType type;
  final double amount;
  final String merchant;
  final String? note;
  final String categoryId;
  final String accountId;
  final DateTime dateTime;
  final TransactionSource source;
  final String? bankName;
  final String? cardLastFour;
  final String? rawSms;
  final String? smsHash;
  final String? receiptPath;
  final bool needsReview;

  const TransactionModel({
    required this.id,
    required this.type,
    required this.amount,
    required this.merchant,
    this.note,
    required this.categoryId,
    required this.accountId,
    required this.dateTime,
    this.source = TransactionSource.manual,
    this.bankName,
    this.cardLastFour,
    this.rawSms,
    this.smsHash,
    this.receiptPath,
    this.needsReview = false,
  });

  TransactionModel copyWith({
    String? id,
    TransactionType? type,
    double? amount,
    String? merchant,
    String? note,
    String? categoryId,
    String? accountId,
    DateTime? dateTime,
    TransactionSource? source,
    String? bankName,
    String? cardLastFour,
    String? rawSms,
    String? smsHash,
    String? receiptPath,
    bool clearReceipt = false,
    bool? needsReview,
  }) {
    return TransactionModel(
      id: id ?? this.id,
      type: type ?? this.type,
      amount: amount ?? this.amount,
      merchant: merchant ?? this.merchant,
      note: note ?? this.note,
      categoryId: categoryId ?? this.categoryId,
      accountId: accountId ?? this.accountId,
      dateTime: dateTime ?? this.dateTime,
      source: source ?? this.source,
      bankName: bankName ?? this.bankName,
      cardLastFour: cardLastFour ?? this.cardLastFour,
      rawSms: rawSms ?? this.rawSms,
      smsHash: smsHash ?? this.smsHash,
      receiptPath: clearReceipt ? null : (receiptPath ?? this.receiptPath),
      needsReview: needsReview ?? this.needsReview,
    );
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'type': type.name,
        'amount': amount,
        'merchant': merchant,
        'note': note,
        'category_id': categoryId,
        'account_id': accountId,
        'date_time': dateTime.millisecondsSinceEpoch,
        'source': source.name,
        'bank_name': bankName,
        'card_last_four': cardLastFour,
        'raw_sms': rawSms,
        'sms_hash': smsHash,
        'receipt_path': receiptPath,
        'needs_review': needsReview ? 1 : 0,
      };

  factory TransactionModel.fromMap(Map<String, Object?> map) =>
      TransactionModel(
        id: map['id'] as String,
        type: (map['type'] as String) == 'income'
            ? TransactionType.income
            : TransactionType.expense,
        amount: (map['amount'] as num).toDouble(),
        merchant: (map['merchant'] as String?) ?? 'Transaction',
        note: map['note'] as String?,
        categoryId: (map['category_id'] as String?) ?? 'cat_other',
        accountId: (map['account_id'] as String?) ?? 'acc_cash',
        dateTime: DateTime.fromMillisecondsSinceEpoch(
          (map['date_time'] as num).toInt(),
        ),
        source: (map['source'] as String?) == 'sms'
            ? TransactionSource.sms
            : TransactionSource.manual,
        bankName: map['bank_name'] as String?,
        cardLastFour: map['card_last_four'] as String?,
        rawSms: map['raw_sms'] as String?,
        smsHash: map['sms_hash'] as String?,
        receiptPath: map['receipt_path'] as String?,
        needsReview: (map['needs_review'] as num?)?.toInt() == 1,
      );
}
