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
  await financeProvider.initialize(
    smsAutoTrackEnabled: appState.smsAutoTrack,
    currencySymbol: appState.currencySymbol,
  );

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
