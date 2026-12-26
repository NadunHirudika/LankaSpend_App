import 'package:flutter_test/flutter_test.dart';
import 'package:lankaspend/core/services/sms_parser_service.dart';
import 'package:lankaspend/models/sms_rule_model.dart';
import 'package:lankaspend/models/transaction_model.dart';

void main() {
  late SmsParserService parser;

  setUp(() {
    parser = SmsParserService();
  });

  group('Sri Lankan Bank SMS Parsing', () {
    test('parses Commercial Bank POS debit & skips available balance', () {
      final result = parser.parse(
        sender: 'COMBANK',
        body:
            'POS purchase of LKR 4,850.00 at KEELLS SUPER RAJAGIRIYA on card ending 4821. Avl Bal: LKR 124,200.50.',
        timestamp: DateTime(2026, 12, 20, 14, 30),
      );

      expect(result.isTransaction, isTrue);
      expect(result.type, TransactionType.expense);
      expect(result.amount, 4850.00);
      expect(result.bankName, 'Commercial Bank');
      expect(result.cardLastFour, '4821');
      expect(result.categoryId, 'cat_groceries');
    });

    test('parses Sampath Bank salary credit', () {
      final result = parser.parse(
        sender: 'SAMPATH',
        body:
            'Your Sampath A/C ending 7719 credited with Rs. 245,000.00. Narration: MONTHLY SALARY.',
      );

      expect(result.isTransaction, isTrue);
      expect(result.type, TransactionType.income);
      expect(result.amount, 245000.00);
      expect(result.bankName, 'Sampath Bank');
      expect(result.cardLastFour, '7719');
      expect(result.categoryId, 'cat_salary');
    });

    test('parses FriMi PickMe Food payment', () {
      final result = parser.parse(
        sender: 'FRIMI',
        body: 'FriMi: LKR 1,350.00 paid to PICKME FOOD from wallet 3302.',
      );

      expect(result.isTransaction, isTrue);
      expect(result.type, TransactionType.expense);
      expect(result.amount, 1350.00);
      expect(result.bankName, 'FriMi');
      expect(result.categoryId, 'cat_food');
    });

    test('parses BOC ATM withdrawal', () {
      final result = parser.parse(
        sender: 'BOC',
        body:
            'BOC Alert: LKR 10,000.00 withdrawn from ATM at Nugegoda on A/C xx5512. Bal: LKR 42,000.00.',
      );

      expect(result.isTransaction, isTrue);
      expect(result.type, TransactionType.expense);
      expect(result.amount, 10000.00);
      expect(result.bankName, 'Bank of Ceylon');
      expect(result.cardLastFour, '5512');
      expect(result.categoryId, 'cat_atm');
    });

    test('parses Dialog Genie utility bill payment', () {
      final result = parser.parse(
        sender: 'GENIE',
        body: 'Genie: Payment of Rs. 3,450.50 to DIALOG AXIATA completed.',
      );

      expect(result.isTransaction, isTrue);
      expect(result.type, TransactionType.expense);
      expect(result.amount, 3450.50);
      expect(result.bankName, 'Genie');
      expect(result.categoryId, 'cat_telecom');
    });

    test("parses People's Bank CEB payment", () {
      final result = parser.parse(
        sender: 'PEOPLES',
        body:
            "People's Bank: LKR 8,740.00 debited from A/C ending 1094 for CEB electricity bill.",
      );

      expect(result.isTransaction, isTrue);
      expect(result.type, TransactionType.expense);
      expect(result.amount, 8740.00);
      expect(result.bankName, "People's Bank");
      expect(result.cardLastFour, '1094');
      expect(result.categoryId, 'cat_bills');
    });

    test('parses HNB refund as income', () {
      final result = parser.parse(
        sender: 'HNB',
        body:
            'HNB Alert: Refund of LKR 5,200.00 credited to card *9045 from DARAZ.',
      );

      expect(result.isTransaction, isTrue);
      expect(result.type, TransactionType.income);
      expect(result.amount, 5200.00);
      expect(result.bankName, 'HNB');
      expect(result.cardLastFour, '9045');
      expect(result.categoryId, 'cat_refund');
    });

    test('parses NTB, Seylan, and DFCC transactions', () {
      final ntb = parser.parse(
        sender: 'NTB',
        body: 'NTB: LKR 2,200.00 spent at UBER on card *1122.',
      );
      expect(ntb.isTransaction, isTrue);
      expect(ntb.bankName, 'NTB');
      expect(ntb.categoryId, 'cat_transport');

      final seylan = parser.parse(
        sender: 'SEYLAN',
        body: 'Seylan Card *4455 purchase of Rs. 6,000.00 at ARPICO SUPERCENTRE.',
      );
      expect(seylan.isTransaction, isTrue);
      expect(seylan.bankName, 'Seylan Bank');
      expect(seylan.categoryId, 'cat_groceries');

      final dfcc = parser.parse(
        sender: 'DFCC',
        body: 'DFCC: LKR 3,900.00 paid to NETFLIX via card *8877.',
      );
      expect(dfcc.isTransaction, isTrue);
      expect(dfcc.bankName, 'DFCC Bank');
      expect(dfcc.categoryId, 'cat_entertainment');
    });

    test('extracts date and time embedded in SMS body', () {
      final result = parser.parse(
        sender: 'COMBANK',
        body:
            'Purchase of LKR 1,250.00 at BARISTA on 15/11/2026 09:45 AM card *4821.',
      );

      expect(result.isTransaction, isTrue);
      expect(result.dateTime.year, 2026);
      expect(result.dateTime.month, 11);
      expect(result.dateTime.day, 15);
      expect(result.dateTime.hour, 9);
      expect(result.dateTime.minute, 45);
    });

    test('parses amounts correctly with or without commas', () {
      final noCommaDecimal = parser.parse(
        sender: 'COMBANK',
        body: 'POS purchase of Rs. 1012.50 at KEELLS on card *4821.',
      );
      expect(noCommaDecimal.isTransaction, isTrue);
      expect(noCommaDecimal.amount, 1012.50);

      final withComma = parser.parse(
        sender: 'COMBANK',
        body: 'POS purchase of Rs1,012.50 at KEELLS on card *4821.',
      );
      expect(withComma.isTransaction, isTrue);
      expect(withComma.amount, 1012.50);

      final noCommaInt = parser.parse(
        sender: 'SAMPATH',
        body: 'Debited LKR 12500 from A/C ending 7719 at DARAZ.',
      );
      expect(noCommaInt.isTransaction, isTrue);
      expect(noCommaInt.amount, 12500.00);

      final noSpaceColon = parser.parse(
        sender: 'HNB',
        body: 'Payment LKR: 4850.75 at BARISTA on card *9045.',
      );
      expect(noSpaceColon.isTransaction, isTrue);
      expect(noSpaceColon.amount, 4850.75);

      final noSpaceDot = parser.parse(
        sender: 'BOC',
        body: 'BOC Alert: Rs.1012.50 paid to DIALOG.',
      );
      expect(noSpaceDot.isTransaction, isTrue);
      expect(noSpaceDot.amount, 1012.50);

      final southAsianComma = parser.parse(
        sender: 'SAMPATH',
        body: 'Your A/C 7719 credited with LKR 1,25,000.50 salary.',
      );
      expect(southAsianComma.isTransaction, isTrue);
      expect(southAsianComma.amount, 125000.50);
    });
  });

  group('Strict Junk Filter', () {
    test('ignores OTP messages containing amounts', () {
      final result = parser.parse(
        sender: 'HNB',
        body:
            'Your OTP for online transaction of LKR 12,000.00 is 482913. Do not share this code.',
      );

      expect(result.isTransaction, isFalse);
      expect(result.reason.toLowerCase(), contains('otp'));
    });

    test('ignores promotional and offer messages', () {
      final result = parser.parse(
        sender: 'NTB',
        body:
            'Exclusive offer! Enjoy 25% off at ODEL with your NTB card valid till 31 Dec. T&C apply.',
      );

      expect(result.isTransaction, isFalse);
      expect(result.reason.toLowerCase(), contains('promotional'));
    });

    test('ignores declined / failed transactions', () {
      final result = parser.parse(
        sender: 'BOC',
        body:
            'Transaction of LKR 8,500.00 at DARAZ declined due to insufficient balance.',
      );

      expect(result.isTransaction, isFalse);
      expect(result.reason.toLowerCase(), contains('declined'));
    });

    test('ignores login and security alerts', () {
      final result = parser.parse(
        sender: 'COMBANK',
        body: 'Alert: You have logged in to ComBank Digital from a new device.',
      );

      expect(result.isTransaction, isFalse);
      expect(result.reason.toLowerCase(), contains('login'));
    });
  });

  group('Custom Rules & Deduplication', () {
    test('applies custom merchant category rule over built-in mapping', () {
      const rule = SmsRuleModel(
        id: 'r1',
        keyword: 'my gym',
        ruleType: SmsRuleType.merchantCategory,
        categoryId: 'cat_health',
      );
      final result = parser.parse(
        sender: 'COMBANK',
        body: 'LKR 7,500.00 paid to MY GYM COLOMBO on card *4821.',
        customRules: const [rule],
      );

      expect(result.isTransaction, isTrue);
      expect(result.categoryId, 'cat_health');
    });

    test('applies custom ignore keyword rule', () {
      const rule = SmsRuleModel(
        id: 'r2',
        keyword: 'standing order reminder',
        ruleType: SmsRuleType.ignoreKeyword,
      );
      final result = parser.parse(
        sender: 'SAMPATH',
        body: 'Standing order reminder: LKR 20,000.00 due tomorrow.',
        customRules: const [rule],
      );

      expect(result.isTransaction, isFalse);
    });

    test('produces identical deduplication hash for duplicate SMS alerts', () {
      final t1 = DateTime(2026, 12, 20, 10, 0, 10);
      final t2 = DateTime(2026, 12, 20, 10, 0, 50);

      final r1 = parser.parse(
        sender: 'COMBANK',
        body: 'LKR 2,500.00 spent at KEELLS on card *4821.',
        timestamp: t1,
      );
      final r2 = parser.parse(
        sender: 'COMBANK',
        body: 'LKR 2,500.00 spent at   KEELLS on card *4821.',
        timestamp: t2,
      );

      expect(r1.smsHash, equals(r2.smsHash));
    });

    test('blocks duplicate alert forwarded by Truecaller or resent with different wording', () {
      final t1 = DateTime(2026, 12, 26, 12, 10, 0);
      final t2 = DateTime(2026, 12, 26, 12, 13, 30);

      final existing = TransactionModel(
        id: 'tx_existing',
        type: TransactionType.expense,
        amount: 4850.00,
        merchant: 'Keells Super Rajagiriya',
        categoryId: 'cat_groceries',
        accountId: 'acc_other',
        dateTime: t1,
        source: TransactionSource.sms,
        bankName: 'Commercial Bank',
        cardLastFour: '4821',
      );

      final truecallerDup = parser.parse(
        sender: 'Truecaller',
        body: 'Debit Alert: LKR 4,850.00 spent on card 4821.',
        timestamp: t2,
      );

      expect(truecallerDup.isTransaction, isTrue);
      expect(
        SmsParserService.isSemanticDuplicate(
          incoming: truecallerDup,
          existing: existing,
        ),
        isTrue,
      );
    });

    test('allows legitimate distinct same-amount transactions at different merchants', () {
      final t1 = DateTime(2026, 12, 26, 12, 10, 0);
      final t2 = DateTime(2026, 12, 26, 12, 14, 0);

      final existing = TransactionModel(
        id: 'tx_1',
        type: TransactionType.expense,
        amount: 1500.00,
        merchant: 'PickMe Ride',
        categoryId: 'cat_transport',
        accountId: 'acc_frimi',
        dateTime: t1,
        source: TransactionSource.sms,
        bankName: 'FriMi',
      );

      final secondPurchase = parser.parse(
        sender: 'COMBANK',
        body: 'POS purchase of LKR 1,500.00 at BARISTA COFFEE on card *4821.',
        timestamp: t2,
      );

      expect(secondPurchase.isTransaction, isTrue);
      expect(
        SmsParserService.isSemanticDuplicate(
          incoming: secondPurchase,
          existing: existing,
        ),
        isFalse,
      );
    });

    test('ignores Truecaller caller-ID / spam alert SMS noise', () {
      final result = parser.parse(
        sender: 'Truecaller',
        body: 'Truecaller identified +94771234567 as Spam alert.',
      );

      expect(result.isTransaction, isFalse);
      expect(result.reason.toLowerCase(), contains('truecaller'));
    });

    test('merges LPAY debit SMS and Fund transfer Successful confirmation (incl. Rs. 25 fee)', () {
      final debitSms = parser.parse(
        sender: 'PEOPLES',
        body:
            'Dear Sir/Madam, Your A/C 341-2002****98 has been debited by Rs. 50025.00 (LPAY TFR @21:26 17/12/2026).[Av_Bal: Rs. 16384.17 at the time of SMS generated]',
      );
      final confirmSms = parser.parse(
        sender: 'PEOPLES',
        body:
            'Fund transfer  Successful. LKR 50000.00 to Bank Of Ceylon - BOC Account 0075554434 on 2026-12-17 21:26:54. Call 1961',
      );

      // Both amounts and timestamps parse cleanly (Av_Bal skipped, yyyy-MM-dd supported)
      expect(debitSms.isTransaction, isTrue);
      expect(debitSms.amount, 50025.00);
      expect(debitSms.dateTime, DateTime(2026, 12, 17, 21, 26));

      expect(confirmSms.isTransaction, isTrue);
      expect(confirmSms.amount, 50000.00);
      expect(confirmSms.dateTime, DateTime(2026, 12, 17, 21, 26));

      // Order 1: Scan inbox reads confirmation (newest) FIRST, then debit SMS
      final existingFromConfirm = TransactionModel(
        id: 'tx_confirm',
        type: confirmSms.type!,
        amount: confirmSms.amount!,
        merchant: confirmSms.merchant!,
        categoryId: confirmSms.categoryId!,
        accountId: 'acc_other',
        dateTime: confirmSms.dateTime,
        source: TransactionSource.sms,
        bankName: confirmSms.bankName,
        rawSms: confirmSms.rawBody,
      );

      expect(
        SmsParserService.isTransferPairDuplicate(
          incoming: debitSms,
          existing: existingFromConfirm,
        ),
        isTrue,
      );

      final merged1 = SmsParserService.mergeTransferPair(
        existing: existingFromConfirm,
        incoming: debitSms,
        preferredDebitAccountId: 'acc_peoples',
      );
      expect(merged1.amount, 50025.00);
      expect(merged1.accountId, 'acc_peoples');
      expect(merged1.merchant, contains('Bank Of Ceylon'));
      expect(merged1.note, contains('Rs. 25.00'));

      // Order 2: Live SMS receives debit FIRST, then confirmation
      final existingFromDebit = TransactionModel(
        id: 'tx_debit',
        type: debitSms.type!,
        amount: debitSms.amount!,
        merchant: debitSms.merchant!,
        categoryId: debitSms.categoryId!,
        accountId: 'acc_peoples',
        dateTime: debitSms.dateTime,
        source: TransactionSource.sms,
        bankName: debitSms.bankName,
        rawSms: debitSms.rawBody,
      );

      expect(
        SmsParserService.isTransferPairDuplicate(
          incoming: confirmSms,
          existing: existingFromDebit,
        ),
        isTrue,
      );

      final merged2 = SmsParserService.mergeTransferPair(
        existing: existingFromDebit,
        incoming: confirmSms,
      );
      expect(merged2.amount, 50025.00);
      expect(merged2.merchant, contains('Bank Of Ceylon'));
      expect(merged2.note, contains('Rs. 25.00'));
    });
  });
}
