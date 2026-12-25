import 'transaction_model.dart';

class ParsedSmsResult {
  final bool isTransaction;
  final String reason;
  final TransactionType? type;
  final double? amount;
  final String? bankName;
  final String? bankKey;
  final String? merchant;
  final String? cardLastFour;
  final String? categoryId;
  final DateTime dateTime;
  final String smsHash;
  final String sender;
  final String rawBody;
  final double confidence;

  const ParsedSmsResult({
    required this.isTransaction,
    required this.reason,
    this.type,
    this.amount,
    this.bankName,
    this.bankKey,
    this.merchant,
    this.cardLastFour,
    this.categoryId,
    required this.dateTime,
    required this.smsHash,
    required this.sender,
    required this.rawBody,
    this.confidence = 0.0,
  });

  factory ParsedSmsResult.ignored({
    required String reason,
    required String sender,
    required String rawBody,
    required DateTime dateTime,
    required String smsHash,
    String? bankName,
  }) {
    return ParsedSmsResult(
      isTransaction: false,
      reason: reason,
      bankName: bankName,
      dateTime: dateTime,
      smsHash: smsHash,
      sender: sender,
      rawBody: rawBody,
      confidence: 0.0,
    );
  }
}
