import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'core/services/notification_service.dart';
import 'providers/app_state_provider.dart';
import 'providers/finance_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await NotificationService.instance.initialize();

  final appState = AppStateProvider();
  await appState.load();

  final financeProvider = FinanceProvider();
  financeProvider.autoBackupEnabled = appState.autoBackupEnabled;
  financeProvider.onBackupCompleted = appState.applyBackupMetadata;

  await financeProvider.initialize(
    smsAutoTrackEnabled: appState.smsAutoTrack,
    currencySymbol: appState.currencySymbol,
  );

  // Run an automatic local backup if enabled and none was done in the last 24 hours.
  if (appState.autoBackupEnabled) {
    final last = appState.lastBackupAt;
    final stale = last == null ||
        DateTime.now().difference(last) > const Duration(hours: 24);
    if (stale) {
      await financeProvider.runAutoBackupNow();
    }
  }

  NotificationService.instance.onNotificationTap = (_) {
    appState.setNavIndex(0);
  };

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: appState),
        ChangeNotifierProvider.value(value: financeProvider),
      ],
      child: const LankaSpendApp(),
    ),
  );
}
