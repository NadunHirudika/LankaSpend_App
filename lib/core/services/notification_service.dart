import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../models/transaction_model.dart';
import '../constants/app_constants.dart';
import '../utils/formatters.dart';

/// Local notification service using flutter_local_notifications v23 named-parameter API.
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;
  void Function(String? transactionId)? onNotificationTap;

  Future<void> initialize() async {
    if (_initialized || !Platform.isAndroid) return;

    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const settings = InitializationSettings(android: androidSettings);

    try {
      await _plugin.initialize(
        settings: settings,
        onDidReceiveNotificationResponse: (NotificationResponse response) {
          if (response.payload != null && response.payload!.isNotEmpty) {
            onNotificationTap?.call(response.payload);
          }
        },
      );
      _initialized = true;
    } catch (_) {
      // Ignore initialization errors on unsupported/headless environments.
    }
  }

  Future<bool> requestPermission() async {
    if (!Platform.isAndroid) return false;
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final granted = await android?.requestNotificationsPermission();
      return granted ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> showAutoLoggedTransaction(
    TransactionModel tx, {
    required String categoryName,
    String currencySymbol = 'Rs.',
  }) async {
    if (!_initialized) {
      await initialize();
    }
    if (!_initialized) return;

    final isIncome = tx.type == TransactionType.income;
    final prefix = isIncome ? 'Income detected' : 'Expense detected';
    final formatted = Formatters.currency(tx.amount, symbol: currencySymbol);

    const androidDetails = AndroidNotificationDetails(
      AppConstants.notifChannelId,
      AppConstants.notifChannelName,
      channelDescription: AppConstants.notifChannelDesc,
      importance: Importance.high,
      priority: Priority.high,
      icon: '@mipmap/ic_launcher',
      styleInformation: BigTextStyleInformation(''),
    );

    const details = NotificationDetails(android: androidDetails);

    try {
      await _plugin.show(
        id: tx.id.hashCode & 0x7FFFFFFF,
        title: '$prefix: $formatted',
        body: '${tx.merchant} • $categoryName. Tap to review or change category.',
        notificationDetails: details,
        payload: tx.id,
      );
    } catch (_) {
      // Non-fatal if notifications are suppressed by OS.
    }
  }
}
