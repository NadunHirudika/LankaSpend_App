import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../core/constants/default_data.dart';
import '../core/database/database_helper.dart';
import '../core/services/backup_service.dart';
import '../core/services/notification_service.dart';
import '../core/services/sms_bridge_service.dart';
import '../core/services/sms_parser_service.dart';
import '../core/utils/formatters.dart';
import '../models/account_model.dart';
import '../models/budget_model.dart';
import '../models/category_model.dart';
import '../models/parsed_sms_result.dart';
import '../models/savings_goal_model.dart';
import '../models/sms_rule_model.dart';
import '../models/transaction_model.dart';

class FinanceProvider extends ChangeNotifier {
  final DatabaseHelper _db = DatabaseHelper.instance;
  final SmsParserService parser = SmsParserService();
  final Uuid _uuid = const Uuid();

  List<AccountModel> _accounts = [];
  List<CategoryModel> _categories = [];
  List<TransactionModel> _transactions = [];
  List<BudgetModel> _budgets = [];
  List<SavingsGoalModel> _goals = [];
  List<SmsRuleModel> _smsRules = [];

  bool _isLoading = true;
  bool _hasSmsPermissions = false;
  bool _isScanningSms = false;
  bool autoBackupEnabled = true;
  void Function(BackupMetadata meta)? onBackupCompleted;
  Timer? _autoBackupTimer;
  StreamSubscription<RawSmsMessage>? _smsSub;

  List<AccountModel> get accounts => _accounts;
  List<CategoryModel> get categories => _categories;
  List<TransactionModel> get transactions => _transactions;
  List<BudgetModel> get budgets => _budgets;
  List<SavingsGoalModel> get goals => _goals;
  List<SmsRuleModel> get smsRules => _smsRules;
  bool get isLoading => _isLoading;
  bool get hasSmsPermissions => _hasSmsPermissions;
  bool get isScanningSms => _isScanningSms;

  CategoryModel categoryById(String id) {
    return _categories.firstWhere(
      (c) => c.id == id,
      orElse: () => _categories.firstWhere(
        (c) => c.id == 'cat_other',
        orElse: () => const CategoryModel(
          id: 'cat_other',
          name: 'Other',
          type: 'both',
          iconKey: 'category',
          colorValue: 0xFF94A3B8,
        ),
      ),
    );
  }

  AccountModel accountById(String id) {
    return _accounts.firstWhere(
      (a) => a.id == id,
      orElse: () => _accounts.isNotEmpty
          ? _accounts.first
          : const AccountModel(
              id: 'acc_cash',
              name: 'Cash Wallet',
              type: AccountType.cash,
              colorValue: 0xFF10B981,
              iconKey: 'payments',
              isDefault: true,
            ),
    );
  }

  double balanceForAccount(String accountId) {
    final acc = accountById(accountId);
    double balance = acc.initialBalance;
    for (final tx in _transactions) {
      if (tx.accountId != accountId) continue;
      if (tx.type == TransactionType.income) {
        balance += tx.amount;
      } else {
        balance -= tx.amount;
      }
    }
    return balance;
  }

  double get totalBalance {
    double sum = 0;
    for (final acc in _accounts) {
      sum += balanceForAccount(acc.id);
    }
    return sum;
  }

  List<TransactionModel> get pendingSmsReviews =>
      _transactions.where((t) => t.needsReview).toList();

  double monthlyIncome([DateTime? month]) {
    final target = month ?? DateTime.now();
    final key = Formatters.monthKey(target);
    return _transactions
        .where((t) =>
            t.type == TransactionType.income &&
            Formatters.monthKey(t.dateTime) == key)
        .fold(0.0, (sum, t) => sum + t.amount);
  }

  double monthlyExpense([DateTime? month]) {
    final target = month ?? DateTime.now();
    final key = Formatters.monthKey(target);
    return _transactions
        .where((t) =>
            t.type == TransactionType.expense &&
            Formatters.monthKey(t.dateTime) == key)
        .fold(0.0, (sum, t) => sum + t.amount);
  }

  /// Calculates Safe-to-Spend Today based on remaining budget pool (or remaining
  /// monthly income) divided by remaining days in the current month.
  double get safeToSpendToday {
    final now = DateTime.now();
    final mKey = Formatters.monthKey(now);
    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final remainingDays = (daysInMonth - now.day + 1).clamp(1, 31);

    final monthBudgets = _budgets.where((b) => b.monthKey == mKey).toList();
    final totalBudget =
        monthBudgets.fold(0.0, (sum, b) => sum + b.monthlyLimit);

    final spentThisMonth = monthlyExpense(now);
    final incomeThisMonth = monthlyIncome(now);

    if (totalBudget > 0) {
      final remaining = (totalBudget - spentThisMonth).clamp(0.0, double.infinity);
      return remaining / remainingDays;
    }

    if (incomeThisMonth > spentThisMonth) {
      return (incomeThisMonth - spentThisMonth) / remainingDays;
    }

    return 0.0;
  }

  double spentForCategory(String categoryId, String monthKey) {
    return _transactions
        .where((t) =>
            t.type == TransactionType.expense &&
            t.categoryId == categoryId &&
            Formatters.monthKey(t.dateTime) == monthKey)
        .fold(0.0, (sum, t) => sum + t.amount);
  }

  Future<void> initialize({
    required bool smsAutoTrackEnabled,
    required String currencySymbol,
  }) async {
    await refreshAll();
    _hasSmsPermissions = await SmsBridgeService.instance.hasPermissions();
    notifyListeners();

    if (smsAutoTrackEnabled && SmsBridgeService.instance.isSupported) {
      await _startSmsListener(currencySymbol: currencySymbol);
      if (_hasSmsPermissions) {
        await drainQueuedBackgroundSms(currencySymbol: currencySymbol);
      }
    }
  }

  Future<void> refreshAll() async {
    _isLoading = true;
    notifyListeners();

    final results = await Future.wait([
      _db.getAccounts(),
      _db.getCategories(),
      _db.getTransactions(),
      _db.getBudgets(),
      _db.getSavingsGoals(),
      _db.getSmsRules(),
    ]);

    _accounts = results[0] as List<AccountModel>;
    _categories = results[1] as List<CategoryModel>;
    _transactions = results[2] as List<TransactionModel>;
    _budgets = results[3] as List<BudgetModel>;
    _goals = results[4] as List<SavingsGoalModel>;
    _smsRules = results[5] as List<SmsRuleModel>;
    _isLoading = false;
    notifyListeners();
  }

  void _scheduleAutoBackup() {
    if (!autoBackupEnabled) return;
    _autoBackupTimer?.cancel();
    _autoBackupTimer = Timer(const Duration(seconds: 2), () async {
      try {
        final meta = await BackupService.instance.performAutoBackup();
        onBackupCompleted?.call(meta);
      } catch (_) {
        // Non-fatal in background auto-backup.
      }
    });
  }

  Future<BackupMetadata?> runAutoBackupNow() async {
    try {
      final meta = await BackupService.instance.performAutoBackup();
      onBackupCompleted?.call(meta);
      return meta;
    } catch (_) {
      return null;
    }
  }

  // ---- Transactions CRUD ----
  Future<void> addTransaction(TransactionModel tx) async {
    await _db.insertTransaction(tx);
    _transactions = [tx, ..._transactions]
      ..sort((a, b) => b.dateTime.compareTo(a.dateTime));
    notifyListeners();
    _scheduleAutoBackup();
  }

  Future<void> updateTransaction(TransactionModel tx) async {
    await _db.updateTransaction(tx);
    final idx = _transactions.indexWhere((t) => t.id == tx.id);
    if (idx != -1) {
      _transactions[idx] = tx;
      _transactions.sort((a, b) => b.dateTime.compareTo(a.dateTime));
    }
    notifyListeners();
    _scheduleAutoBackup();
  }

  Future<void> deleteTransaction(String id) async {
    await _db.deleteTransaction(id);
    _transactions.removeWhere((t) => t.id == id);
    notifyListeners();
    _scheduleAutoBackup();
  }

  Future<void> approvePendingTransaction(
    TransactionModel tx, {
    String? newCategoryId,
  }) async {
    final updated = tx.copyWith(
      categoryId: newCategoryId ?? tx.categoryId,
      needsReview: false,
    );
    await updateTransaction(updated);
  }

  // ---- Accounts CRUD ----
  Future<void> saveAccount(AccountModel account) async {
    await _db.upsertAccount(account);
    final idx = _accounts.indexWhere((a) => a.id == account.id);
    if (idx != -1) {
      _accounts[idx] = account;
    } else {
      _accounts.add(account);
    }
    notifyListeners();
    _scheduleAutoBackup();
  }

  Future<void> deleteAccount(String id) async {
    await _db.deleteAccount(id);
    await refreshAll();
    _scheduleAutoBackup();
  }

  // ---- Budgets CRUD ----
  Future<void> saveBudget(BudgetModel budget) async {
    await _db.upsertBudget(budget);
    final idx = _budgets.indexWhere((b) => b.id == budget.id);
    if (idx != -1) {
      _budgets[idx] = budget;
    } else {
      _budgets.add(budget);
    }
    notifyListeners();
    _scheduleAutoBackup();
  }

  Future<void> deleteBudget(String id) async {
    await _db.deleteBudget(id);
    _budgets.removeWhere((b) => b.id == id);
    notifyListeners();
    _scheduleAutoBackup();
  }

  // ---- Savings Goals CRUD ----
  Future<void> saveGoal(SavingsGoalModel goal) async {
    await _db.upsertGoal(goal);
    final idx = _goals.indexWhere((g) => g.id == goal.id);
    if (idx != -1) {
      _goals[idx] = goal;
    } else {
      _goals.insert(0, goal);
    }
    notifyListeners();
    _scheduleAutoBackup();
  }

  Future<void> contributeToGoal(String goalId, double amount) async {
    final idx = _goals.indexWhere((g) => g.id == goalId);
    if (idx == -1) return;
    final current = _goals[idx];
    final updated = current.copyWith(
      savedAmount: (current.savedAmount + amount).clamp(0.0, double.infinity),
    );
    await saveGoal(updated);
  }

  Future<void> deleteGoal(String id) async {
    await _db.deleteGoal(id);
    _goals.removeWhere((g) => g.id == id);
    notifyListeners();
    _scheduleAutoBackup();
  }

  // ---- SMS Rules CRUD ----
  Future<void> saveSmsRule(SmsRuleModel rule) async {
    await _db.upsertSmsRule(rule);
    final idx = _smsRules.indexWhere((r) => r.id == rule.id);
    if (idx != -1) {
      _smsRules[idx] = rule;
    } else {
      _smsRules.add(rule);
      _smsRules.sort((a, b) => a.keyword.compareTo(b.keyword));
    }
    notifyListeners();
    _scheduleAutoBackup();
  }

  Future<void> deleteSmsRule(String id) async {
    await _db.deleteSmsRule(id);
    _smsRules.removeWhere((r) => r.id == id);
    notifyListeners();
    _scheduleAutoBackup();
  }

  // ---- SMS Bridge & Auto-Tracking ----
  Future<bool> requestSmsPermissions({String currencySymbol = 'Rs.'}) async {
    final granted = await SmsBridgeService.instance.requestPermissions();
    _hasSmsPermissions = granted;
    notifyListeners();
    if (granted) {
      await NotificationService.instance.requestPermission();
      await _startSmsListener(currencySymbol: currencySymbol);
    }
    return granted;
  }

  Future<void> _startSmsListener({required String currencySymbol}) async {
    await _smsSub?.cancel();
    _smsSub = SmsBridgeService.instance.incomingSmsStream.listen((raw) async {
      await _processIncomingSms(
        raw,
        notifyUser: true,
        currencySymbol: currencySymbol,
      );
    });
  }

  Future<void> stopSmsListener() async {
    await _smsSub?.cancel();
    _smsSub = null;
  }

  Future<int> drainQueuedBackgroundSms({String currencySymbol = 'Rs.'}) async {
    final queued = await SmsBridgeService.instance.drainPendingSms();
    int added = 0;
    for (final raw in queued) {
      final ok = await _processIncomingSms(
        raw,
        notifyUser: true,
        currencySymbol: currencySymbol,
      );
      if (ok) added++;
    }
    return added;
  }

  /// Scans inbox SMS messages from the past [days] days and imports unique bank transactions.
  Future<SmsScanSummary> scanPastSms({
    required int days,
    String currencySymbol = 'Rs.',
  }) async {
    if (!SmsBridgeService.instance.isSupported) {
      return const SmsScanSummary(
        totalScanned: 0,
        importedCount: 0,
        duplicateCount: 0,
        ignoredCount: 0,
        permissionMissing: false,
        unsupportedPlatform: true,
      );
    }

    if (!_hasSmsPermissions) {
      final granted = await requestSmsPermissions(currencySymbol: currencySymbol);
      if (!granted) {
        return const SmsScanSummary(
          totalScanned: 0,
          importedCount: 0,
          duplicateCount: 0,
          ignoredCount: 0,
          permissionMissing: true,
        );
      }
    }

    _isScanningSms = true;
    notifyListeners();

    int imported = 0;
    int duplicates = 0;
    int ignored = 0;

    try {
      final messages = await SmsBridgeService.instance.scanPastSms(days: days);
      for (final raw in messages) {
        final parsed = parser.parse(
          sender: raw.sender,
          body: raw.body,
          timestamp: raw.timestamp,
          customRules: _smsRules,
        );
        if (!parsed.isTransaction) {
          ignored++;
          continue;
        }
        final isDup = await _deduplicateOrMergeSms(parsed);
        if (isDup) {
          await _db.markSmsHashProcessed(parsed.smsHash);
          duplicates++;
          continue;
        }
        final tx = _buildTransactionFromParsed(parsed, needsReview: true);
        await _db.insertTransaction(tx);
        _transactions.add(tx);
        imported++;
      }

      if (imported > 0) {
        _transactions.sort((a, b) => b.dateTime.compareTo(a.dateTime));
        _scheduleAutoBackup();
      }

      return SmsScanSummary(
        totalScanned: messages.length,
        importedCount: imported,
        duplicateCount: duplicates,
        ignoredCount: ignored,
      );
    } finally {
      _isScanningSms = false;
      notifyListeners();
    }
  }

  Future<bool> _processIncomingSms(
    RawSmsMessage raw, {
    required bool notifyUser,
    required String currencySymbol,
  }) async {
    final parsed = parser.parse(
      sender: raw.sender,
      body: raw.body,
      timestamp: raw.timestamp,
      customRules: _smsRules,
    );
    if (!parsed.isTransaction) return false;

    final isDup = await _deduplicateOrMergeSms(parsed);
    if (isDup) {
      await _db.markSmsHashProcessed(parsed.smsHash);
      return false;
    }

    final tx = _buildTransactionFromParsed(parsed, needsReview: true);
    await addTransaction(tx);

    if (notifyUser) {
      final catName = categoryById(tx.categoryId).name;
      await NotificationService.instance.showAutoLoggedTransaction(
        tx,
        categoryName: catName,
        currencySymbol: currencySymbol,
      );
    }
    return true;
  }

  TransactionModel _buildTransactionFromParsed(
    ParsedSmsResult parsed, {
    required bool needsReview,
  }) {
    final matchedAccount = _matchAccount(parsed);
    return TransactionModel(
      id: _uuid.v4(),
      type: parsed.type ?? TransactionType.expense,
      amount: parsed.amount ?? 0.0,
      merchant: parsed.merchant ?? 'Bank Transaction',
      categoryId: parsed.categoryId ?? 'cat_other',
      accountId: matchedAccount.id,
      dateTime: parsed.dateTime,
      source: TransactionSource.sms,
      bankName: parsed.bankName,
      cardLastFour: parsed.cardLastFour,
      rawSms: parsed.rawBody,
      smsHash: parsed.smsHash,
      needsReview: needsReview,
    );
  }

  /// 4-Layer SMS duplicate check:
  /// 1. Exact SHA-256 hash match
  /// 2. Semantic match inside ±10 min (Truecaller / dual-SIM / resend duplicates)
  /// 3. Interbank transfer pair merge inside ±5 min & ≤ Rs. 150 fee difference
  ///    (merges e.g. Rs. 50,025 LPAY TFR debit + Rs. 50,000 Fund transfer Successful confirmation
  ///    into ONE transaction keeping the actual deducted amount and recipient name!)
  Future<bool> _deduplicateOrMergeSms(ParsedSmsResult parsed) async {
    if (await _db.hasSmsHash(parsed.smsHash)) return true;
    if (parsed.type == null || parsed.amount == null) return false;

    final nearbyExact = await _db.getTransactionsNear(
      center: parsed.dateTime,
      window: const Duration(minutes: 10),
      type: parsed.type!,
      amount: parsed.amount!,
      amountTolerance: 0.01,
    );
    for (final existing in nearbyExact) {
      if (SmsParserService.isSemanticDuplicate(
        incoming: parsed,
        existing: existing,
      )) {
        return true;
      }
    }

    // Interbank transfer pair check (debit incl. fee + confirmation receipt)
    if (parsed.type == TransactionType.expense) {
      final nearbyTransfer = await _db.getTransactionsNear(
        center: parsed.dateTime,
        window: const Duration(minutes: 5),
        type: TransactionType.expense,
        amount: parsed.amount!,
        amountTolerance: 150.0,
      );
      for (final existing in nearbyTransfer) {
        if (SmsParserService.isTransferPairDuplicate(
          incoming: parsed,
          existing: existing,
        )) {
          final merged = SmsParserService.mergeTransferPair(
            existing: existing,
            incoming: parsed,
            preferredDebitAccountId: _matchAccount(parsed).id,
          );
          await _db.updateTransaction(merged);
          final idx = _transactions.indexWhere((t) => t.id == existing.id);
          if (idx != -1) {
            _transactions[idx] = merged;
          }
          notifyListeners();
          _scheduleAutoBackup();
          return true;
        }
      }
    }

    return false;
  }

  AccountModel _matchAccount(ParsedSmsResult parsed) {
    // 1. Match by card / account last 4 digits
    if (parsed.cardLastFour != null) {
      final byDigits = _accounts.where(
        (a) => a.lastFour != null && a.lastFour == parsed.cardLastFour,
      );
      if (byDigits.isNotEmpty) return byDigits.first;
    }

    // 2. Match by user-configured SMS Sender Tag
    final senderLower = parsed.sender.toLowerCase();
    final bankLower = (parsed.bankName ?? '').toLowerCase();
    final byTag = _accounts.where((a) {
      final tag = a.smsSenderTag?.trim().toLowerCase();
      if (tag == null || tag.isEmpty) return false;
      return senderLower.contains(tag) || bankLower.contains(tag);
    });
    if (byTag.isNotEmpty) return byTag.first;

    // 3. Match by bankKey
    if (parsed.bankKey != null) {
      final byBank = _accounts.where(
        (a) =>
            a.bankKey != null &&
            a.bankKey!.toLowerCase() == parsed.bankKey!.toLowerCase(),
      );
      if (byBank.isNotEmpty) return byBank.first;
    }

    // 4. Fallback to "Other / Unassigned" so unlinked bank SMS never pollute Cash Wallet
    final unassigned = _accounts.where(
      (a) => a.id == DefaultData.unassignedAccountId || a.type == AccountType.other,
    );
    if (unassigned.isNotEmpty) return unassigned.first;
    return _accounts.first;
  }

  Future<void> resetDemoData() async {
    await _db.clearSampleTransactionsAndReseed();
    await refreshAll();
    _scheduleAutoBackup();
  }

  Future<void> clearAllData() async {
    await _db.clearAllData();
    await refreshAll();
    _scheduleAutoBackup();
  }

  @override
  void dispose() {
    _autoBackupTimer?.cancel();
    _smsSub?.cancel();
    super.dispose();
  }
}

class SmsScanSummary {
  final int totalScanned;
  final int importedCount;
  final int duplicateCount;
  final int ignoredCount;
  final bool permissionMissing;
  final bool unsupportedPlatform;

  const SmsScanSummary({
    required this.totalScanned,
    required this.importedCount,
    required this.duplicateCount,
    required this.ignoredCount,
    this.permissionMissing = false,
    this.unsupportedPlatform = false,
  });
}
