import 'dart:convert';
import 'package:crypto/crypto.dart';

import '../../models/parsed_sms_result.dart';
import '../../models/sms_rule_model.dart';
import '../../models/transaction_model.dart';

class _BankProfile {
  final String key;
  final String displayName;
  final List<String> senderHints;
  final List<String> bodyHints;

  const _BankProfile({
    required this.key,
    required this.displayName,
    required this.senderHints,
    required this.bodyHints,
  });
}

/// Pure-Dart, unit-testable SMS parser tailored for Sri Lankan banks & wallets.
/// Strictly filters OTPs, promos, login alerts, and failed/declined messages.
class SmsParserService {
  SmsParserService();

  static const List<_BankProfile> _sriLankanBanks = [
    _BankProfile(
      key: 'combank',
      displayName: 'Commercial Bank',
      senderHints: ['combank', 'cbcsms', 'commercial', 'com bank'],
      bodyHints: ['commercial bank', 'combank', 'com bank', 'q+'],
    ),
    _BankProfile(
      key: 'sampath',
      displayName: 'Sampath Bank',
      senderHints: ['sampath', 'vishwa', 'sb alert'],
      bodyHints: ['sampath bank', 'sampathcard', 'sampath', 'vishwa'],
    ),
    _BankProfile(
      key: 'boc',
      displayName: 'Bank of Ceylon',
      senderHints: ['boc', 'smartpay', 'bocalert'],
      bodyHints: ['bank of ceylon', 'boc ', 'b-app', 'smartpay'],
    ),
    _BankProfile(
      key: 'peoples',
      displayName: "People's Bank",
      senderHints: ['peoples', 'pbwave', 'pbank', "people's"],
      bodyHints: ["people's bank", 'peoples bank', 'peoples wave', 'pb account'],
    ),
    _BankProfile(
      key: 'hnb',
      displayName: 'HNB',
      senderHints: ['hnb', 'hnbalert', 'hatton'],
      bodyHints: ['hatton national', 'hnb ', 'hnb card', 'hnb solo'],
    ),
    _BankProfile(
      key: 'ntb',
      displayName: 'NTB',
      senderHints: ['ntb', 'nations', 'amex'],
      bodyHints: ['nations trust', 'ntb ', 'nations mobile'],
    ),
    _BankProfile(
      key: 'seylan',
      displayName: 'Seylan Bank',
      senderHints: ['seylan', 'seylanalert'],
      bodyHints: ['seylan bank', 'seylan card', 'seylan'],
    ),
    _BankProfile(
      key: 'dfcc',
      displayName: 'DFCC Bank',
      senderHints: ['dfcc', 'dfccbank'],
      bodyHints: ['dfcc bank', 'dfcc virtual', 'dfcc'],
    ),
    _BankProfile(
      key: 'frimi',
      displayName: 'FriMi',
      senderHints: ['frimi'],
      bodyHints: ['frimi'],
    ),
    _BankProfile(
      key: 'genie',
      displayName: 'Genie',
      senderHints: ['genie', 'ezcash', 'ez cash'],
      bodyHints: ['genie', 'dialog genie', 'ez cash', 'ezcash'],
    ),
    _BankProfile(
      key: 'ndb',
      displayName: 'NDB Bank',
      senderHints: ['ndb', 'neos'],
      bodyHints: ['ndb bank', 'ndb neos', 'ndb card'],
    ),
    _BankProfile(
      key: 'panasia',
      displayName: 'Pan Asia Bank',
      senderHints: ['pabc', 'panasia', 'pan asia'],
      bodyHints: ['pan asia', 'pabc'],
    ),
    _BankProfile(
      key: 'cargillsbank',
      displayName: 'Cargills Bank',
      senderHints: ['cargillsbnk', 'cbank'],
      bodyHints: ['cargills bank'],
    ),
    _BankProfile(
      key: 'unionbank',
      displayName: 'Union Bank',
      senderHints: ['unionbank', 'ubgo'],
      bodyHints: ['union bank', 'ubgo'],
    ),
  ];

  /// Strict ignore keywords (OTP, security, promos, declined/failed).
  static final List<RegExp> _otpPatterns = [
    RegExp(r'\botp\b', caseSensitive: false),
    RegExp(r'one[\s-]?time[\s-]?(pass|password|pin|code)', caseSensitive: false),
    RegExp(r'verification\s+code', caseSensitive: false),
    RegExp(r'security\s+code', caseSensitive: false),
    RegExp(r'do\s+not\s+share\s+(this|your|the)', caseSensitive: false),
    RegExp(r'use\s+\d{4,8}\s+as\s+your', caseSensitive: false),
    RegExp(r'passcode\s+for', caseSensitive: false),
  ];

  static final List<RegExp> _declinedPatterns = [
    RegExp(r'\bdeclined\b', caseSensitive: false),
    RegExp(r'\bfailed\b', caseSensitive: false),
    RegExp(r'\bunsuccessful\b', caseSensitive: false),
    RegExp(r'\binsufficient\s+(funds|balance)\b', caseSensitive: false),
    RegExp(r'\binvalid\s+(pin|cvv|card|expiry)\b', caseSensitive: false),
    RegExp(r'\breversed\b', caseSensitive: false),
    RegExp(r'\bcancelled\b|\bcanceled\b', caseSensitive: false),
    RegExp(r'\bnot\s+processed\b', caseSensitive: false),
    RegExp(r'\brejected\b', caseSensitive: false),
  ];

  static final List<RegExp> _loginAlertPatterns = [
    RegExp(r'logged\s+in\s+(to|from|successfully)', caseSensitive: false),
    RegExp(r'new\s+login\s+detected', caseSensitive: false),
    RegExp(r'login\s+alert', caseSensitive: false),
    RegExp(r'password\s+(has\s+been\s+)?changed', caseSensitive: false),
    RegExp(r'pin\s+(has\s+been\s+)?changed', caseSensitive: false),
    RegExp(r'device\s+registered', caseSensitive: false),
  ];

  static final List<RegExp> _thirdPartyNoisePatterns = [
    RegExp(r'truecaller\s+(identified|spam|caller|alert|backup)',
        caseSensitive: false),
    RegExp(r'\bspam\s+(alert|warning|detected)\b', caseSensitive: false),
    RegExp(r'\bmissed\s+call\s+alert\b', caseSensitive: false),
    RegExp(r'\bcaller\s+id\b', caseSensitive: false),
    RegExp(r'\bwho\s+called\s+you\b', caseSensitive: false),
  ];

  static final List<RegExp> _promoPatterns = [
    RegExp(r'\b(offer|discount|cashback\s+up\s+to|win\s+a|lucky\s+draw)\b',
        caseSensitive: false),
    RegExp(r'\b\d{1,2}%\s*off\b', caseSensitive: false),
    RegExp(r'\bapply\s+now\b|\bpre[\s-]?approved\b|\bpromo\s+code\b',
        caseSensitive: false),
    RegExp(r'\b0%\s*installment|\beasy\s+payment\s+plan\b',
        caseSensitive: false),
    RegExp(r'\bvalid\s+till\b|\bvalid\s+until\b|\bt&c\s*apply\b|\bterms\s+apply\b',
        caseSensitive: false),
    RegExp(r'\bexclusive\s+offer\b|\bflash\s+sale\b|\bunsubscribe\b',
        caseSensitive: false),
  ];

  static final List<RegExp> _incomeKeywords = [
    RegExp(r'\bcredited\b', caseSensitive: false),
    RegExp(r'\breceived\b', caseSensitive: false),
    RegExp(r'\bdeposited\b', caseSensitive: false),
    RegExp(r'\bdeposit\b', caseSensitive: false),
    RegExp(r'\bsalary\b', caseSensitive: false),
    RegExp(r'\brefund\b|\brefunded\b', caseSensitive: false),
    RegExp(r'\bcr\b', caseSensitive: false),
    RegExp(r'\bcashback\s+credited\b', caseSensitive: false),
    RegExp(r'\binward\b', caseSensitive: false),
  ];

  static final List<RegExp> _expenseKeywords = [
    RegExp(r'\bdebited\b', caseSensitive: false),
    RegExp(r'\bspent\b', caseSensitive: false),
    RegExp(r'\bpurchase\b|\bpurchased\b', caseSensitive: false),
    RegExp(r'\bwithdrawn\b|\bwithdrawal\b', caseSensitive: false),
    RegExp(r'\bpaid\b', caseSensitive: false),
    RegExp(r'\bpayment\b', caseSensitive: false),
    RegExp(r'\bdr\b', caseSensitive: false),
    RegExp(r'\bpos\b', caseSensitive: false),
    RegExp(r'\batm\b', caseSensitive: false),
    RegExp(r'\bcharged\b', caseSensitive: false),
    RegExp(r'\btransferred\s+to\b|\bfund\s+transfer\b', caseSensitive: false),
    RegExp(r'\bdeducted\b', caseSensitive: false),
    RegExp(r'\bsettled\b', caseSensitive: false),
    RegExp(r'\btransaction\s+of\b', caseSensitive: false),
  ];

  /// Sri Lankan merchant -> category auto-mapping table (ordered specific -> general).
  static const Map<String, String> _merchantCategoryMap = {
    // Food & Dining
    'pickme food': 'cat_food',
    'uber eats': 'cat_food',
    'ubereats': 'cat_food',
    'kfc': 'cat_food',
    'mcdonald': 'cat_food',
    'pizza hut': 'cat_food',
    'pizzahut': 'cat_food',
    'domino': 'cat_food',
    'barista': 'cat_food',
    'java lounge': 'cat_food',
    'dinemore': 'cat_food',
    'burger king': 'cat_food',
    'caravan fresh': 'cat_food',
    'perera & sons': 'cat_food',
    'perera and sons': 'cat_food',
    'fab': 'cat_food',
    'restaurant': 'cat_food',
    'cafe': 'cat_food',
    'bakery': 'cat_food',
    'coffee': 'cat_food',
    'hotel': 'cat_food',
    // Groceries
    'keells': 'cat_groceries',
    'cargills': 'cat_groceries',
    'food city': 'cat_groceries',
    'arpico': 'cat_groceries',
    'laugfs super': 'cat_groceries',
    'glomark': 'cat_groceries',
    'spar': 'cat_groceries',
    'supermarket': 'cat_groceries',
    'sathosa': 'cat_groceries',
    'softlogic glomark': 'cat_groceries',
    // Transport
    'pickme': 'cat_transport',
    'uber': 'cat_transport',
    'kangaroo': 'cat_transport',
    'railway': 'cat_transport',
    'highway': 'cat_transport',
    'toll': 'cat_transport',
    'sltb': 'cat_transport',
    // Fuel
    'ceypetco': 'cat_fuel',
    'lioc': 'cat_fuel',
    'sinopec': 'cat_fuel',
    'ioc ': 'cat_fuel',
    'fuel': 'cat_fuel',
    'petrol': 'cat_fuel',
    'filling station': 'cat_fuel',
    // Telecom / Internet
    'dialog': 'cat_telecom',
    'mobitel': 'cat_telecom',
    'sltmobitel': 'cat_telecom',
    'slt': 'cat_telecom',
    'hutch': 'cat_telecom',
    'airtel': 'cat_telecom',
    'lanka bell': 'cat_telecom',
    'broadband': 'cat_telecom',
    'reload': 'cat_telecom',
    // Bills & Utilities
    'ceb': 'cat_bills',
    'leco': 'cat_bills',
    'nwsdb': 'cat_bills',
    'water board': 'cat_bills',
    'electricity': 'cat_bills',
    'insurance': 'cat_bills',
    'ceylinco': 'cat_bills',
    'aia ': 'cat_bills',
    'union assurance': 'cat_bills',
    // Shopping
    'daraz': 'cat_shopping',
    'kapruka': 'cat_shopping',
    'odel': 'cat_shopping',
    'nolimit': 'cat_shopping',
    'fashion bug': 'cat_shopping',
    'cool planet': 'cat_shopping',
    'singer': 'cat_shopping',
    'abans': 'cat_shopping',
    'damro': 'cat_shopping',
    'softlogic': 'cat_shopping',
    'aliexpress': 'cat_shopping',
    'amazon': 'cat_shopping',
    'kandy': 'cat_shopping',
    // Entertainment
    'netflix': 'cat_entertainment',
    'spotify': 'cat_entertainment',
    'youtube': 'cat_entertainment',
    'scope cinema': 'cat_entertainment',
    'pvr': 'cat_entertainment',
    'cinema': 'cat_entertainment',
    'apple.com': 'cat_entertainment',
    'google play': 'cat_entertainment',
    'steam': 'cat_entertainment',
    // Health
    'asiri': 'cat_health',
    'nawaloka': 'cat_health',
    'lanka hospital': 'cat_health',
    'durdans': 'cat_health',
    'ninewells': 'cat_health',
    'hemas': 'cat_health',
    'pharmacy': 'cat_health',
    'healthguard': 'cat_health',
    'osu sala': 'cat_health',
    'channel': 'cat_health',
    'echanneling': 'cat_health',
    // Education
    'university': 'cat_education',
    'sliit': 'cat_education',
    'nsbm': 'cat_education',
    'iit': 'cat_education',
    'udemy': 'cat_education',
    'coursera': 'cat_education',
    'bookshop': 'cat_education',
    'sarasavi': 'cat_education',
    'md gunasena': 'cat_education',
  };

  static final RegExp _transferConfirmationPattern = RegExp(
    r'\b(?:fund\s+transfer|transfer|tfr|lpay|ceft|slips|justpay)\b.{0,24}\bsuccess(?:ful(?:ly)?)?\b',
    caseSensitive: false,
  );

  static final RegExp _transferDebitPattern = RegExp(
    r'\b(?:lpay|ceft|slips|justpay|fund\s+transfer|lpay\s+tfr|tfr)\b',
    caseSensitive: false,
  );

  static bool isTransferConfirmationText(String body) =>
      _transferConfirmationPattern.hasMatch(body);

  static bool isTransferDebitText(String body) =>
      _transferDebitPattern.hasMatch(body) &&
      RegExp(r'\b(?:debited|deducted|dr|withdrawn)\b', caseSensitive: false)
          .hasMatch(body);

  /// Detects when an interbank transfer sends TWO SMS alerts for the same transaction:
  /// 1. Account debit SMS including bank/CEFT/LPAY fee (e.g., Rs. 50,025.00 "debited ... LPAY TFR")
  /// 2. Transfer confirmation receipt with principal amount (e.g., LKR 50,000.00 "Fund transfer Successful.")
  ///
  /// Allows a fee difference up to [maxFeeDifference] (default Rs. 150) inside [window] (±5 min).
  static bool isTransferPairDuplicate({
    required ParsedSmsResult incoming,
    required TransactionModel existing,
    Duration window = const Duration(minutes: 5),
    double maxFeeDifference = 150.0,
  }) {
    if (!incoming.isTransaction ||
        incoming.type != TransactionType.expense ||
        existing.type != TransactionType.expense ||
        incoming.amount == null) {
      return false;
    }

    final diffMs = (existing.dateTime.millisecondsSinceEpoch -
            incoming.dateTime.millisecondsSinceEpoch)
        .abs();
    if (diffMs > window.inMilliseconds) return false;

    final amountDiff = (existing.amount - incoming.amount!).abs();
    if (amountDiff > maxFeeDifference) return false;

    final inBody = incoming.rawBody;
    final exBody = existing.rawSms ?? existing.merchant;

    final inIsConfirm = isTransferConfirmationText(inBody);
    final exIsConfirm = isTransferConfirmationText(exBody);
    final inIsDebit = isTransferDebitText(inBody);
    final exIsDebit = isTransferDebitText(exBody);

    // Classic pair: one confirmation receipt + one debit alert (either order!)
    if ((inIsConfirm && exIsDebit) || (exIsConfirm && inIsDebit)) {
      return true;
    }
    // Also catch confirmation paired with a generic "has been debited" SMS
    final inHasDebit =
        RegExp(r'\bhas\s+been\s+debited\b|\bdebited\s+by\b', caseSensitive: false)
            .hasMatch(inBody);
    final exHasDebit =
        RegExp(r'\bhas\s+been\s+debited\b|\bdebited\s+by\b', caseSensitive: false)
            .hasMatch(exBody);
    if ((inIsConfirm && exHasDebit) || (exIsConfirm && inHasDebit)) {
      return true;
    }

    return false;
  }

  /// Merges a matched transfer debit SMS + confirmation SMS into a single accurate transaction:
  /// keeps the higher amount (actual amount deducted including fee) and the clearer recipient name.
  static TransactionModel mergeTransferPair({
    required TransactionModel existing,
    required ParsedSmsResult incoming,
    String? preferredDebitAccountId,
  }) {
    final inIsConfirm = isTransferConfirmationText(incoming.rawBody);
    final inIsDebit = isTransferDebitText(incoming.rawBody) ||
        RegExp(r'\bhas\s+been\s+debited\b|\bdebited\s+by\b', caseSensitive: false)
            .hasMatch(incoming.rawBody);
    final incomingAmount = incoming.amount ?? existing.amount;
    final highestAmount =
        incomingAmount > existing.amount ? incomingAmount : existing.amount;
    final lowerAmount =
        incomingAmount < existing.amount ? incomingAmount : existing.amount;
    final fee = highestAmount - lowerAmount;

    bool isGenericMerchant(String? name) {
      if (name == null || name.trim().isEmpty) return true;
      final l = name.toLowerCase().trim();
      return l.endsWith('transaction') ||
          l.endsWith('credit') ||
          l == 'bank' ||
          l == 'bank sms' ||
          l == 'bank transaction' ||
          l == 'bank credit';
    }

    // Prefer the recipient name from the confirmation SMS when available.
    String bestMerchant = existing.merchant;
    if (inIsConfirm && !isGenericMerchant(incoming.merchant)) {
      bestMerchant = incoming.merchant!;
    } else if (isGenericMerchant(existing.merchant) &&
        !isGenericMerchant(incoming.merchant)) {
      bestMerchant = incoming.merchant!;
    }

    String? note = existing.note;
    if (fee >= 0.50) {
      final feeStr = 'Incl. Rs. ${fee.toStringAsFixed(2)} transfer fee';
      note = (note == null || note.isEmpty) ? feeStr : (note.contains('transfer fee') ? note : '$note • $feeStr');
    }

    // Prefer debit SMS's account/bank/card metadata when incoming is the debit SMS.
    final useIncomingAccount =
        inIsDebit && preferredDebitAccountId != null && !inIsConfirm;

    return existing.copyWith(
      amount: highestAmount,
      merchant: bestMerchant,
      note: note,
      accountId: useIncomingAccount ? preferredDebitAccountId : existing.accountId,
      bankName: useIncomingAccount ? (incoming.bankName ?? existing.bankName) : existing.bankName,
      cardLastFour: existing.cardLastFour ?? incoming.cardLastFour,
      rawSms: existing.rawSms == null
          ? incoming.rawBody
          : (existing.rawSms!.contains(incoming.rawBody)
              ? existing.rawSms
              : '${existing.rawSms}\n---\n${incoming.rawBody}'),
    );
  }

  /// Checks whether an incoming parsed SMS represents the same real-world transaction
  /// as an already-saved transaction (prevents double-counting from Truecaller alerts,
  /// dual-SIM duplicates, or bank resend SMS with slightly different wording/timestamps).
  static bool isSemanticDuplicate({
    required ParsedSmsResult incoming,
    required TransactionModel existing,
    Duration window = const Duration(minutes: 10),
  }) {
    if (!incoming.isTransaction || incoming.type == null || incoming.amount == null) {
      return false;
    }
    if (existing.type != incoming.type) return false;
    if ((existing.amount - incoming.amount!).abs() >= 0.01) return false;

    final diffMs =
        (existing.dateTime.millisecondsSinceEpoch - incoming.dateTime.millisecondsSinceEpoch)
            .abs();
    if (diffMs > window.inMilliseconds) return false;

    // Exact same card/account last 4 digits inside the window
    if (incoming.cardLastFour != null &&
        existing.cardLastFour != null &&
        incoming.cardLastFour == existing.cardLastFour) {
      return true;
    }

    // Same bank inside the window with same exact amount
    if (incoming.bankName != null &&
        existing.bankName != null &&
        incoming.bankName!.toLowerCase() == existing.bankName!.toLowerCase()) {
      return true;
    }

    // Re-broadcasted via Truecaller / caller-ID wrapper app
    final senderLower = incoming.sender.toLowerCase();
    final bodyLower = incoming.rawBody.toLowerCase();
    if (senderLower.contains('truecaller') || bodyLower.contains('truecaller')) {
      return true;
    }

    // Normalized merchant similarity / overlap check
    String norm(String s) =>
        s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9\s]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

    final mIn = norm(incoming.merchant ?? '');
    final mEx = norm(existing.merchant);
    final isGenericIn =
        mIn.isEmpty || mIn.endsWith('transaction') || mIn.endsWith('credit');
    final isGenericEx =
        mEx.isEmpty || mEx.endsWith('transaction') || mEx.endsWith('credit');

    if (isGenericIn || isGenericEx) {
      return true;
    }
    if (mIn == mEx || mIn.contains(mEx) || mEx.contains(mIn)) {
      return true;
    }

    final wordsIn = mIn.split(' ').where((w) => w.length >= 3).toSet();
    final wordsEx = mEx.split(' ').where((w) => w.length >= 3).toSet();
    if (wordsIn.isNotEmpty && wordsEx.isNotEmpty) {
      final shared = wordsIn.intersection(wordsEx);
      if (shared.isNotEmpty) return true;
    }

    return false;
  }

  /// Computes a deterministic deduplication hash based on amount, rounded time window,
  /// and normalized snippet of the SMS body.
  static String computeSmsHash({
    required String sender,
    required String body,
    required DateTime dateTime,
    double? amount,
  }) {
    // Round timestamp to 2-minute bucket so dual-SIM / duplicate alerts deduplicate reliably.
    final bucket = (dateTime.millisecondsSinceEpoch ~/ 120000);
    final normalizedBody = body.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
    final key = amount != null
        ? '${amount.toStringAsFixed(2)}|$bucket|$normalizedBody'
        : '${sender.toLowerCase()}|$bucket|$normalizedBody';
    return sha256.convert(utf8.encode(key)).toString();
  }

  ParsedSmsResult parse({
    required String sender,
    required String body,
    DateTime? timestamp,
    List<SmsRuleModel> customRules = const [],
  }) {
    final receivedAt = timestamp ?? DateTime.now();
    final cleanBody = body.trim();
    final cleanSender = sender.trim();
    final bank = _detectBank(cleanSender, cleanBody);
    final preliminaryHash = computeSmsHash(
      sender: cleanSender,
      body: cleanBody,
      dateTime: receivedAt,
    );

    if (cleanBody.isEmpty) {
      return ParsedSmsResult.ignored(
        reason: 'Empty SMS body',
        sender: cleanSender,
        rawBody: cleanBody,
        dateTime: receivedAt,
        smsHash: preliminaryHash,
      );
    }

    final lowerBody = cleanBody.toLowerCase();

    // 1. Custom ignore rules take highest priority
    for (final rule in customRules) {
      if (rule.enabled &&
          rule.ruleType == SmsRuleType.ignoreKeyword &&
          rule.keyword.trim().isNotEmpty &&
          lowerBody.contains(rule.keyword.toLowerCase().trim())) {
        return ParsedSmsResult.ignored(
          reason: 'Matched custom ignore rule: "${rule.keyword}"',
          sender: cleanSender,
          rawBody: cleanBody,
          dateTime: receivedAt,
          smsHash: preliminaryHash,
          bankName: bank?.displayName,
        );
      }
    }

    // 2. Strict OTP filter
    for (final pattern in _otpPatterns) {
      if (pattern.hasMatch(cleanBody)) {
        return ParsedSmsResult.ignored(
          reason: 'Filtered OTP / verification code message',
          sender: cleanSender,
          rawBody: cleanBody,
          dateTime: receivedAt,
          smsHash: preliminaryHash,
          bankName: bank?.displayName,
        );
      }
    }

    // 3. Declined / failed / reversed filter
    for (final pattern in _declinedPatterns) {
      if (pattern.hasMatch(cleanBody)) {
        return ParsedSmsResult.ignored(
          reason: 'Filtered declined, failed, or reversed alert',
          sender: cleanSender,
          rawBody: cleanBody,
          dateTime: receivedAt,
          smsHash: preliminaryHash,
          bankName: bank?.displayName,
        );
      }
    }

    // 4. Login / security alert filter
    for (final pattern in _loginAlertPatterns) {
      if (pattern.hasMatch(cleanBody)) {
        return ParsedSmsResult.ignored(
          reason: 'Filtered login or security alert',
          sender: cleanSender,
          rawBody: cleanBody,
          dateTime: receivedAt,
          smsHash: preliminaryHash,
          bankName: bank?.displayName,
        );
      }
    }

    // 4b. Third-party caller-ID / spam / Truecaller noise filter
    for (final pattern in _thirdPartyNoisePatterns) {
      if (pattern.hasMatch(cleanBody)) {
        return ParsedSmsResult.ignored(
          reason: 'Filtered caller-ID / spam / Truecaller notification SMS',
          sender: cleanSender,
          rawBody: cleanBody,
          dateTime: receivedAt,
          smsHash: preliminaryHash,
          bankName: bank?.displayName,
        );
      }
    }

    // 5. Detect transaction direction (custom rules first, then built-in keywords)
    final type = _detectTransactionType(cleanBody, lowerBody, customRules);

    // 6. Strict Promo filter (if promo patterns match and it's not a clear debit/credit receipt)
    final isPromo = _promoPatterns.any((p) => p.hasMatch(cleanBody));
    final hasStrongVerb = RegExp(
      r'\b(debited|credited|withdrawn|deposited|pos\s+purchase|paid\s+to|spent\s+at|purchase\s+of)\b',
      caseSensitive: false,
    ).hasMatch(cleanBody);
    if (isPromo && !hasStrongVerb) {
      return ParsedSmsResult.ignored(
        reason: 'Filtered promotional / offer SMS',
        sender: cleanSender,
        rawBody: cleanBody,
        dateTime: receivedAt,
        smsHash: preliminaryHash,
        bankName: bank?.displayName,
      );
    }

    if (type == null) {
      return ParsedSmsResult.ignored(
        reason: 'No debit/credit transaction keywords detected',
        sender: cleanSender,
        rawBody: cleanBody,
        dateTime: receivedAt,
        smsHash: preliminaryHash,
        bankName: bank?.displayName,
      );
    }

    // 7. Extract amount (preferring the transaction amount, skipping available balance)
    final amount = _extractAmount(cleanBody);
    if (amount == null || amount <= 0) {
      return ParsedSmsResult.ignored(
        reason: 'Could not extract a valid LKR/Rs. transaction amount',
        sender: cleanSender,
        rawBody: cleanBody,
        dateTime: receivedAt,
        smsHash: preliminaryHash,
        bankName: bank?.displayName,
      );
    }

    // 8. Extract card/account last 4 digits, merchant, date/time
    final lastFour = _extractLastFour(cleanBody);
    final extractedDate = _extractDateTime(cleanBody, receivedAt);
    final merchant = _extractMerchant(cleanBody, type, bank?.displayName);
    final categoryId = _categorize(
      merchant: merchant,
      rawBody: cleanBody,
      type: type,
      customRules: customRules,
    );

    final finalHash = computeSmsHash(
      sender: cleanSender,
      body: cleanBody,
      dateTime: extractedDate,
      amount: amount,
    );

    double confidence = 0.65;
    if (bank != null) confidence += 0.15;
    if (lastFour != null) confidence += 0.10;
    if (merchant != null && merchant.isNotEmpty) confidence += 0.10;

    return ParsedSmsResult(
      isTransaction: true,
      reason: 'Matched ${bank?.displayName ?? 'generic bank'} ${type.name}',
      type: type,
      amount: amount,
      bankName: bank?.displayName ?? 'Bank SMS',
      bankKey: bank?.key,
      merchant: merchant,
      cardLastFour: lastFour,
      categoryId: categoryId,
      dateTime: extractedDate,
      smsHash: finalHash,
      sender: cleanSender,
      rawBody: cleanBody,
      confidence: confidence.clamp(0.0, 1.0),
    );
  }

  _BankProfile? _detectBank(String sender, String body) {
    final s = sender.toLowerCase();
    final b = body.toLowerCase();

    for (final profile in _sriLankanBanks) {
      if (profile.senderHints.any((h) => s.contains(h))) {
        return profile;
      }
    }
    for (final profile in _sriLankanBanks) {
      if (profile.bodyHints.any((h) => b.contains(h))) {
        return profile;
      }
    }
    return null;
  }

  TransactionType? _detectTransactionType(
    String body,
    String lowerBody,
    List<SmsRuleModel> customRules,
  ) {
    for (final rule in customRules) {
      if (!rule.enabled || rule.keyword.trim().isEmpty) continue;
      final kw = rule.keyword.toLowerCase().trim();
      if (rule.ruleType == SmsRuleType.incomeKeyword && lowerBody.contains(kw)) {
        return TransactionType.income;
      }
      if (rule.ruleType == SmsRuleType.expenseKeyword &&
          lowerBody.contains(kw)) {
        return TransactionType.expense;
      }
    }

    // Check explicit phrases that clarify direction when both words appear
    if (RegExp(r'\bcredited\s+(to|with)\b', caseSensitive: false)
        .hasMatch(body)) {
      return TransactionType.income;
    }
    if (RegExp(r'\bdebited\s+(from|with|by)\b', caseSensitive: false)
        .hasMatch(body)) {
      return TransactionType.expense;
    }
    if (RegExp(r'\b(atm|pos)\s+(withdrawal|purchase|txn|transaction)\b',
            caseSensitive: false)
        .hasMatch(body)) {
      return TransactionType.expense;
    }

    int incomeScore = 0;
    int expenseScore = 0;

    for (final p in _incomeKeywords) {
      if (p.hasMatch(body)) incomeScore++;
    }
    for (final p in _expenseKeywords) {
      if (p.hasMatch(body)) expenseScore++;
    }

    if (incomeScore == 0 && expenseScore == 0) return null;
    if (incomeScore > expenseScore) return TransactionType.income;
    if (expenseScore > incomeScore) return TransactionType.expense;

    // Tie-breaker: "salary" or "refund" strongly implies income
    if (RegExp(r'\b(salary|refund|refunded|deposited)\b', caseSensitive: false)
        .hasMatch(body)) {
      return TransactionType.income;
    }
    return TransactionType.expense;
  }

  /// Extracts the primary transaction amount, avoiding "Avl Bal: LKR ..." values.
  double? _extractAmount(String body) {
    final amountRegex = RegExp(
      r'\b(?:LKR\.?|Rs\.?|SLR\.?)[\s:]*([0-9]{1,3}(?:,[0-9]{2,3})+(?:\.[0-9]{1,2})?|[0-9]+(?:\.[0-9]{1,2})?)',
      caseSensitive: false,
    );

    final matches = amountRegex.allMatches(body).toList();
    if (matches.isEmpty) return null;

    // Filter out amounts immediately preceded by balance words (e.g., "Bal: LKR 50,000", "[Av_Bal: Rs. 16384.17]")
    final balancePrefix = RegExp(
      r'(?:avl\.?\s*bal|av[_\s.]*bal|available\s+balance|avail\s*bal|balance|bal|current\s*bal|curr\s*bal|limit)[\s:is-]*$',
      caseSensitive: false,
    );

    for (final match in matches) {
      final start = match.start;
      final prefixWindow = body.substring(start > 28 ? start - 28 : 0, start);
      if (balancePrefix.hasMatch(prefixWindow)) {
        continue;
      }
      final parsed = _parseNumber(match.group(1));
      if (parsed != null && parsed > 0) return parsed;
    }

    // Fallback: first match if every match was filtered
    return _parseNumber(matches.first.group(1));
  }

  double? _parseNumber(String? raw) {
    if (raw == null) return null;
    final cleaned = raw.replaceAll(',', '').trim();
    return double.tryParse(cleaned);
  }

  String? _extractLastFour(String body) {
    final patterns = [
      RegExp(
        r'(?:card|a/c|ac|acc|account|wallet)\s*(?:no\.?|number|ending(?:\s+with|\s+in)?|#)?\s*[:\-]?\s*[xX\*\.]{0,8}(\d{4})\b',
        caseSensitive: false,
      ),
      RegExp(r'[\*xX]{2,8}(\d{4})\b'),
    ];
    for (final pattern in patterns) {
      final match = pattern.firstMatch(body);
      if (match != null) {
        return match.group(1);
      }
    }
    return null;
  }

  String _extractMerchant(
    String body,
    TransactionType type,
    String? bankName,
  ) {
    final patterns = [
      RegExp(
        r'\bat\s+([A-Za-z0-9&.\-\s/]{2,48}?)(?=\s+(?:on|for|using|via|from|ref|avl|av_bal|bal|card|a/c|dated?|\.|,|$))',
        caseSensitive: false,
      ),
      RegExp(
        r'\bto\s+([A-Za-z0-9&.\-\s/]{2,52}?)(?=\s+(?:on|via|from|ref|avl|av_bal|bal|card|a/c|using|\.|,|$))',
        caseSensitive: false,
      ),
      RegExp(
        r'(?:narration|desc|description|merchant|ref)\s*[:\-]\s*([A-Za-z0-9&.\-\s/]{2,36}?)(?=[.,\n]|$)',
        caseSensitive: false,
      ),
      RegExp(
        r'\bfrom\s+([A-Za-z0-9&.\-\s/]{2,32}?)(?=\s+(?:on|via|ref|avl|bal|\.|,|$))',
        caseSensitive: false,
      ),
    ];

    for (final pattern in patterns) {
      final match = pattern.firstMatch(body);
      if (match != null) {
        var candidate = match.group(1)?.trim() ?? '';
        // Reject generic noise words
        final lower = candidate.toLowerCase();
        if (lower.startsWith('your ') ||
            lower.startsWith('a/c') ||
            lower.startsWith('account') ||
            lower.startsWith('card') ||
            lower.startsWith('wallet') ||
            lower.startsWith('combank') ||
            lower.startsWith('sampath')) {
          continue;
        }
        candidate = candidate.replaceAll(RegExp(r'\s+'), ' ').trim();
        if (candidate.length >= 2) {
          return _titleCase(candidate);
        }
      }
    }

    if (RegExp(r'\batm\b', caseSensitive: false).hasMatch(body)) {
      return 'ATM Withdrawal';
    }
    if (RegExp(r'\bsalary\b', caseSensitive: false).hasMatch(body)) {
      return 'Salary Credit';
    }
    if (RegExp(r'\brefund\b', caseSensitive: false).hasMatch(body)) {
      return 'Refund';
    }
    return type == TransactionType.income
        ? '${bankName ?? 'Bank'} Credit'
        : '${bankName ?? 'Bank'} Transaction';
  }

  String _categorize({
    required String merchant,
    required String rawBody,
    required TransactionType type,
    required List<SmsRuleModel> customRules,
  }) {
    final haystack = '$merchant $rawBody'.toLowerCase();

    // 1. User-defined custom merchant rules win first
    for (final rule in customRules) {
      if (rule.enabled &&
          rule.ruleType == SmsRuleType.merchantCategory &&
          rule.categoryId != null &&
          rule.keyword.trim().isNotEmpty &&
          haystack.contains(rule.keyword.toLowerCase().trim())) {
        return rule.categoryId!;
      }
    }

    if (type == TransactionType.income) {
      if (haystack.contains('salary')) return 'cat_salary';
      if (haystack.contains('refund') || haystack.contains('cashback')) {
        return 'cat_refund';
      }
      if (haystack.contains('interest') || haystack.contains('dividend')) {
        return 'cat_investment';
      }
      return 'cat_other_income';
    }

    // 2. Built-in Sri Lankan merchant mapping
    for (final entry in _merchantCategoryMap.entries) {
      if (haystack.contains(entry.key)) {
        return entry.value;
      }
    }

    if (RegExp(r'\batm\b|\bwithdrawn\b|\bwithdrawal\b', caseSensitive: false)
        .hasMatch(rawBody)) {
      return 'cat_atm';
    }

    return 'cat_other';
  }

  DateTime _extractDateTime(String body, DateTime fallback) {
    // Matches yyyy-mm-dd (e.g. 2026-12-17) OR dd/mm/yyyy / dd-mm-yy (e.g. 17/12/2026)
    final ymd =
        RegExp(r'\b(\d{4})[/-](\d{1,2})[/-](\d{1,2})\b').firstMatch(body);
    final dmy =
        RegExp(r'\b(\d{1,2})[/-](\d{1,2})[/-](\d{2,4})\b').firstMatch(body);
    // Matches 21:26, @21:26, 21:26:54, 09:45 AM
    final timeMatch = RegExp(
      r'@?(\d{1,2}):(\d{2})(?::\d{2})?\s*(am|pm)?\b',
      caseSensitive: false,
    ).firstMatch(body);

    int hour = fallback.hour;
    int minute = fallback.minute;
    if (timeMatch != null) {
      var h = int.tryParse(timeMatch.group(1)!) ?? fallback.hour;
      final m = int.tryParse(timeMatch.group(2)!) ?? fallback.minute;
      final ampm = timeMatch.group(3)?.toLowerCase();
      if (ampm == 'pm' && h < 12) h += 12;
      if (ampm == 'am' && h == 12) h = 0;
      if (h >= 0 && h <= 23 && m >= 0 && m <= 59) {
        hour = h;
        minute = m;
      }
    }

    if (ymd != null) {
      final year = int.tryParse(ymd.group(1)!);
      final month = int.tryParse(ymd.group(2)!);
      final day = int.tryParse(ymd.group(3)!);
      if (year != null &&
          month != null &&
          day != null &&
          month >= 1 &&
          month <= 12 &&
          day >= 1 &&
          day <= 31) {
        try {
          return DateTime(year, month, day, hour, minute);
        } catch (_) {
          return fallback;
        }
      }
    }

    if (dmy != null) {
      final day = int.tryParse(dmy.group(1)!);
      final month = int.tryParse(dmy.group(2)!);
      var year = int.tryParse(dmy.group(3)!);
      if (day != null && month != null && year != null) {
        if (year < 100) year += 2000;
        if (month >= 1 && month <= 12 && day >= 1 && day <= 31) {
          try {
            return DateTime(year, month, day, hour, minute);
          } catch (_) {
            return fallback;
          }
        }
      }
    }

    return fallback;
  }

  String _titleCase(String input) {
    return input
        .split(' ')
        .where((w) => w.isNotEmpty)
        .map((word) {
          if (word.length <= 3 && word == word.toUpperCase()) return word;
          return word[0].toUpperCase() + word.substring(1).toLowerCase();
        })
        .join(' ');
  }
}
