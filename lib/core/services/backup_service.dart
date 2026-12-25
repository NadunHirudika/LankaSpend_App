import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../models/account_model.dart';
import '../../models/category_model.dart';
import '../../models/transaction_model.dart';
import '../database/database_helper.dart';

class BackupService {
  BackupService._();
  static final BackupService instance = BackupService._();

  Future<String> exportJsonBackup() async {
    final data = await DatabaseHelper.instance.exportAllAsJsonMap();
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
    return file.path;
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
