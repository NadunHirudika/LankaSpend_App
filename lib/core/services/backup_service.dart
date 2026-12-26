import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/account_model.dart';
import '../../models/category_model.dart';
import '../../models/transaction_model.dart';
import '../constants/app_constants.dart';
import '../database/database_helper.dart';

class BackupMetadata {
  final DateTime timestamp;
  final String kind; // 'auto' or 'manual'
  final int transactionCount;

  const BackupMetadata({
    required this.timestamp,
    required this.kind,
    required this.transactionCount,
  });
}

class BackupService {
  BackupService._();
  static final BackupService instance = BackupService._();

  Future<File> _autoBackupFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/${AppConstants.autoBackupFileName}');
  }

  Future<bool> hasAutoBackupFile() async {
    try {
      final file = await _autoBackupFile();
      return file.exists();
    } catch (_) {
      return false;
    }
  }

  Future<BackupMetadata?> getLastBackupMetadata() async {
    final prefs = await SharedPreferences.getInstance();
    final ms = prefs.getInt(AppConstants.prefLastBackupAt);
    if (ms == null) return null;
    return BackupMetadata(
      timestamp: DateTime.fromMillisecondsSinceEpoch(ms),
      kind: prefs.getString(AppConstants.prefLastBackupKind) ?? 'auto',
      transactionCount: prefs.getInt(AppConstants.prefLastBackupCount) ?? 0,
    );
  }

  Future<BackupMetadata> _saveMetadata({
    required String kind,
    required int transactionCount,
  }) async {
    final now = DateTime.now();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(AppConstants.prefLastBackupAt, now.millisecondsSinceEpoch);
    await prefs.setString(AppConstants.prefLastBackupKind, kind);
    await prefs.setInt(AppConstants.prefLastBackupCount, transactionCount);
    return BackupMetadata(
      timestamp: now,
      kind: kind,
      transactionCount: transactionCount,
    );
  }

  /// Writes an automatic local JSON snapshot to app documents storage.
  Future<BackupMetadata> performAutoBackup() async {
    final data = await DatabaseHelper.instance.exportAllAsJsonMap();
    final txList = data['transactions'];
    final txCount = txList is List ? txList.length : 0;

    final jsonString = const JsonEncoder.withIndent('  ').convert(data);
    final file = await _autoBackupFile();
    await file.writeAsString(jsonString, flush: true);

    return _saveMetadata(kind: 'auto', transactionCount: txCount);
  }

  Future<int?> restoreLatestAutoBackup() async {
    final file = await _autoBackupFile();
    if (!await file.exists()) return null;
    final raw = await file.readAsString();
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid auto-backup file format.');
    }
    await DatabaseHelper.instance.restoreFromJsonMap(decoded);
    final txList = decoded['transactions'];
    return txList is List ? txList.length : 0;
  }

  Future<bool> shareLatestAutoBackup() async {
    final file = await _autoBackupFile();
    if (!await file.exists()) return false;
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        text: 'LankaSpend latest automatic JSON backup',
        subject: 'LankaSpend Auto Backup',
      ),
    );
    return true;
  }

  Future<BackupMetadata> exportJsonBackup() async {
    final data = await DatabaseHelper.instance.exportAllAsJsonMap();
    final txList = data['transactions'];
    final txCount = txList is List ? txList.length : 0;
    final jsonString = const JsonEncoder.withIndent('  ').convert(data);
    final dir = await getTemporaryDirectory();
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final file = File('${dir.path}/lankaspend_backup_$stamp.json');
    await file.writeAsString(jsonString, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        text: 'LankaSpend offline JSON backup',
        subject: 'LankaSpend Backup',
      ),
    );

    // Keep local auto-backup snapshot in sync as well.
    try {
      final autoFile = await _autoBackupFile();
      await autoFile.writeAsString(jsonString, flush: true);
    } catch (_) {}

    return _saveMetadata(kind: 'manual', transactionCount: txCount);
  }

  Future<String> exportCsvTransactions({
    required List<TransactionModel> transactions,
    required List<CategoryModel> categories,
    required List<AccountModel> accounts,
  }) async {
    final catMap = {for (final c in categories) c.id: c.name};
    final accMap = {for (final a in accounts) a.id: a.name};

    final buffer = StringBuffer();
    buffer.writeln(
      'Date,Type,Amount (LKR),Merchant,Category,Account,Source,Bank,Card Last 4,Note',
    );

    String esc(String? value) {
      final v = (value ?? '').replaceAll('"', '""');
      return '"$v"';
    }

    for (final tx in transactions) {
      buffer.writeln([
        esc(tx.dateTime.toIso8601String()),
        esc(tx.type.name),
        tx.amount.toStringAsFixed(2),
        esc(tx.merchant),
        esc(catMap[tx.categoryId] ?? 'Other'),
        esc(accMap[tx.accountId] ?? 'Wallet'),
        esc(tx.source.name),
        esc(tx.bankName),
        esc(tx.cardLastFour),
        esc(tx.note),
      ].join(','));
    }

    final dir = await getTemporaryDirectory();
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final file = File('${dir.path}/lankaspend_transactions_$stamp.csv');
    await file.writeAsString(buffer.toString(), flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        text: 'LankaSpend transactions CSV export',
        subject: 'LankaSpend Transactions CSV',
      ),
    );
    return file.path;
  }

  /// Imports a JSON backup created by [exportJsonBackup].
  /// Returns the number of restored transactions, or null if cancelled.
  Future<int?> importJsonBackup() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    if (files.isEmpty) return null;

    final file = files.first;
    final bytes = await file.readAsBytes();
    final raw = utf8.decode(bytes);
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid backup file format.');
    }

    await DatabaseHelper.instance.restoreFromJsonMap(decoded);
    final txList = decoded['transactions'];
    return txList is List ? txList.length : 0;
  }
}
