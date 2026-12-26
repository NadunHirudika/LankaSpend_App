import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../models/account_model.dart';
import '../../models/budget_model.dart';
import '../../models/category_model.dart';
import '../../models/savings_goal_model.dart';
import '../../models/sms_rule_model.dart';
import '../../models/transaction_model.dart';
import '../constants/default_data.dart';

class DatabaseHelper {
  DatabaseHelper._();
  static final DatabaseHelper instance = DatabaseHelper._();

  static const String _dbName = 'lankaspend.db';
  static const int _dbVersion = 2;

  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final fullPath = p.join(dbPath, _dbName);

    return openDatabase(
      fullPath,
      version: _dbVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
    );
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      try {
        await db.execute('ALTER TABLE accounts ADD COLUMN sms_sender_tag TEXT');
      } catch (_) {
        // Column may already exist if restored from a v2 backup.
      }
      final unassigned = DefaultData.starterAccounts.firstWhere(
        (a) => a.id == DefaultData.unassignedAccountId,
      );
      await db.insert(
        'accounts',
        unassigned.toMap(),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE accounts (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        type TEXT NOT NULL,
        initial_balance REAL NOT NULL DEFAULT 0,
        last_four TEXT,
        bank_key TEXT,
        sms_sender_tag TEXT,
        color_value INTEGER NOT NULL,
        icon_key TEXT NOT NULL,
        is_default INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE categories (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        type TEXT NOT NULL,
        icon_key TEXT NOT NULL,
        color_value INTEGER NOT NULL,
        is_custom INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE transactions (
        id TEXT PRIMARY KEY,
        type TEXT NOT NULL,
        amount REAL NOT NULL,
        merchant TEXT NOT NULL,
        note TEXT,
        category_id TEXT NOT NULL,
        account_id TEXT NOT NULL,
        date_time INTEGER NOT NULL,
        source TEXT NOT NULL,
        bank_name TEXT,
        card_last_four TEXT,
        raw_sms TEXT,
        sms_hash TEXT UNIQUE,
        receipt_path TEXT,
        needs_review INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute(
      'CREATE INDEX idx_tx_datetime ON transactions(date_time DESC)',
    );
    await db.execute(
      'CREATE INDEX idx_tx_sms_hash ON transactions(sms_hash)',
    );

    await db.execute('''
      CREATE TABLE budgets (
        id TEXT PRIMARY KEY,
        category_id TEXT NOT NULL,
        monthly_limit REAL NOT NULL,
        month_key TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE savings_goals (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        target_amount REAL NOT NULL,
        saved_amount REAL NOT NULL DEFAULT 0,
        target_date INTEGER,
        cover_image_path TEXT,
        color_value INTEGER NOT NULL,
        icon_key TEXT NOT NULL,
        created_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE sms_rules (
        id TEXT PRIMARY KEY,
        keyword TEXT NOT NULL,
        rule_type TEXT NOT NULL,
        category_id TEXT,
        enabled INTEGER NOT NULL DEFAULT 1
      )
    ''');

    await db.execute('''
      CREATE TABLE processed_sms_hashes (
        hash TEXT PRIMARY KEY,
        processed_at INTEGER NOT NULL
      )
    ''');

    await _seedDefaults(db);
  }

  /// Clean start: seeds only categories, starter accounts (Cash + Other), and default SMS rules.
  /// Zero demo transactions, budgets, or savings goals are inserted automatically.
  Future<void> _seedDefaults(Database db) async {
    final batch = db.batch();

    for (final cat in DefaultData.categories) {
      batch.insert('categories', cat.toMap(),
          conflictAlgorithm: ConflictAlgorithm.ignore);
    }
    for (final acc in DefaultData.starterAccounts) {
      batch.insert('accounts', acc.toMap(),
          conflictAlgorithm: ConflictAlgorithm.ignore);
    }
    for (final rule in DefaultData.defaultRules) {
      batch.insert('sms_rules', rule.toMap(),
          conflictAlgorithm: ConflictAlgorithm.ignore);
    }

    await batch.commit(noResult: true);
  }

  // ---- Accounts ----
  Future<List<AccountModel>> getAccounts() async {
    final db = await database;
    final rows = await db.query('accounts');
    return rows.map(AccountModel.fromMap).toList();
  }

  Future<void> upsertAccount(AccountModel account) async {
    final db = await database;
    await db.insert(
      'accounts',
      account.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteAccount(String id) async {
    if (id == DefaultData.cashAccountId ||
        id == DefaultData.unassignedAccountId) {
      return;
    }
    final db = await database;
    await db.transaction((txn) async {
      await txn.update(
        'transactions',
        {'account_id': DefaultData.unassignedAccountId},
        where: 'account_id = ?',
        whereArgs: [id],
      );
      await txn.delete('accounts', where: 'id = ?', whereArgs: [id]);
    });
  }

  // ---- Categories ----
  Future<List<CategoryModel>> getCategories() async {
    final db = await database;
    final rows = await db.query('categories', orderBy: 'is_custom ASC, name ASC');
    return rows.map(CategoryModel.fromMap).toList();
  }

  Future<void> upsertCategory(CategoryModel category) async {
    final db = await database;
    await db.insert(
      'categories',
      category.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ---- Transactions ----
  Future<List<TransactionModel>> getTransactions() async {
    final db = await database;
    final rows = await db.query('transactions', orderBy: 'date_time DESC');
    return rows.map(TransactionModel.fromMap).toList();
  }

  Future<void> insertTransaction(TransactionModel tx) async {
    final db = await database;
    await db.insert(
      'transactions',
      tx.toMap(),
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
    if (tx.smsHash != null) {
      await markSmsHashProcessed(tx.smsHash!);
    }
  }

  Future<void> updateTransaction(TransactionModel tx) async {
    final db = await database;
    await db.update(
      'transactions',
      tx.toMap(),
      where: 'id = ?',
      whereArgs: [tx.id],
    );
  }

  Future<void> deleteTransaction(String id) async {
    final db = await database;
    await db.delete('transactions', where: 'id = ?', whereArgs: [id]);
  }

  // ---- SMS Deduplication ----
  Future<bool> hasSmsHash(String hash) async {
    final db = await database;
    final existing = await db.query(
      'processed_sms_hashes',
      where: 'hash = ?',
      whereArgs: [hash],
      limit: 1,
    );
    if (existing.isNotEmpty) return true;
    final txExisting = await db.query(
      'transactions',
      columns: ['id'],
      where: 'sms_hash = ?',
      whereArgs: [hash],
      limit: 1,
    );
    return txExisting.isNotEmpty;
  }

  Future<void> markSmsHashProcessed(String hash) async {
    final db = await database;
    await db.insert(
      'processed_sms_hashes',
      {
        'hash': hash,
        'processed_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  /// Fetches recent transactions in a sliding time window to detect semantic duplicates
  /// (e.g., Truecaller duplicate alerts, dual-SIM resends, or differently worded bank alerts).
  Future<List<TransactionModel>> getTransactionsNear({
    required DateTime center,
    required Duration window,
    required TransactionType type,
    required double amount,
    double amountTolerance = 0.01,
  }) async {
    final db = await database;
    final startMs = center.subtract(window).millisecondsSinceEpoch;
    final endMs = center.add(window).millisecondsSinceEpoch;
    final rows = await db.query(
      'transactions',
      where: 'type = ? AND ABS(amount - ?) <= ? AND date_time BETWEEN ? AND ?',
      whereArgs: [type.name, amount, amountTolerance, startMs, endMs],
    );
    return rows.map(TransactionModel.fromMap).toList();
  }

  // ---- Budgets ----
  Future<List<BudgetModel>> getBudgets() async {
    final db = await database;
    final rows = await db.query('budgets');
    return rows.map(BudgetModel.fromMap).toList();
  }

  Future<void> upsertBudget(BudgetModel budget) async {
    final db = await database;
    await db.insert(
      'budgets',
      budget.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteBudget(String id) async {
    final db = await database;
    await db.delete('budgets', where: 'id = ?', whereArgs: [id]);
  }

  // ---- Savings Goals ----
  Future<List<SavingsGoalModel>> getSavingsGoals() async {
    final db = await database;
    final rows = await db.query('savings_goals', orderBy: 'created_at DESC');
    return rows.map(SavingsGoalModel.fromMap).toList();
  }

  Future<void> upsertGoal(SavingsGoalModel goal) async {
    final db = await database;
    await db.insert(
      'savings_goals',
      goal.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteGoal(String id) async {
    final db = await database;
    await db.delete('savings_goals', where: 'id = ?', whereArgs: [id]);
  }

  // ---- SMS Rules ----
  Future<List<SmsRuleModel>> getSmsRules() async {
    final db = await database;
    final rows = await db.query('sms_rules', orderBy: 'keyword ASC');
    return rows.map(SmsRuleModel.fromMap).toList();
  }

  Future<void> upsertSmsRule(SmsRuleModel rule) async {
    final db = await database;
    await db.insert(
      'sms_rules',
      rule.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteSmsRule(String id) async {
    final db = await database;
    await db.delete('sms_rules', where: 'id = ?', whereArgs: [id]);
  }

  // ---- Backup / Restore Helpers ----
  Future<Map<String, dynamic>> exportAllAsJsonMap() async {
    final accounts = await getAccounts();
    final categories = await getCategories();
    final transactions = await getTransactions();
    final budgets = await getBudgets();
    final goals = await getSavingsGoals();
    final rules = await getSmsRules();

    return {
      'app': 'LankaSpend',
      'version': _dbVersion,
      'exported_at': DateTime.now().toIso8601String(),
      'accounts': accounts.map((e) => e.toMap()).toList(),
      'categories': categories.map((e) => e.toMap()).toList(),
      'transactions': transactions.map((e) => e.toMap()).toList(),
      'budgets': budgets.map((e) => e.toMap()).toList(),
      'savings_goals': goals.map((e) => e.toMap()).toList(),
      'sms_rules': rules.map((e) => e.toMap()).toList(),
    };
  }

  Future<void> restoreFromJsonMap(Map<String, dynamic> data) async {
    final db = await database;
    await db.transaction((txn) async {
      final batch = txn.batch();

      void upsertList(String table, dynamic list) {
        if (list is! List) return;
        for (final item in list) {
          if (item is Map) {
            batch.insert(
              table,
              Map<String, Object?>.from(item),
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          }
        }
      }

      upsertList('categories', data['categories']);
      upsertList('accounts', data['accounts']);
      upsertList('transactions', data['transactions']);
      upsertList('budgets', data['budgets']);
      upsertList('savings_goals', data['savings_goals']);
      upsertList('sms_rules', data['sms_rules']);

      await batch.commit(noResult: true);
    });
  }

  Future<void> clearSampleTransactionsAndReseed() async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('transactions');
      await txn.delete('processed_sms_hashes');
      await txn.delete('budgets');
      await txn.delete('savings_goals');
      await txn.delete('accounts');
      final now = DateTime.now();
      for (final acc in DefaultData.demoAccounts) {
        await txn.insert('accounts', acc.toMap(),
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final bud in DefaultData.seedBudgets(now)) {
        await txn.insert('budgets', bud.toMap());
      }
      for (final goal in DefaultData.seedGoals(now)) {
        await txn.insert('savings_goals', goal.toMap());
      }
      for (final tx in DefaultData.seedTransactions(now)) {
        await txn.insert('transactions', tx.toMap());
      }
    });
  }

  /// Clears all transactions, budgets, goals, and resets accounts to clean starter accounts.
  Future<void> clearAllData() async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('transactions');
      await txn.delete('processed_sms_hashes');
      await txn.delete('budgets');
      await txn.delete('savings_goals');
      await txn.delete('accounts');
      for (final acc in DefaultData.starterAccounts) {
        await txn.insert('accounts', acc.toMap(),
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }
}
