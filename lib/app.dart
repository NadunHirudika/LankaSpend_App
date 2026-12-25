import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/theme/app_theme.dart';
import 'features/analytics/analytics_screen.dart';
import 'features/budgets/budgets_goals_screen.dart';
import 'features/home/home_screen.dart';
import 'features/lock/app_lock_screen.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/transactions/quick_entry_sheet.dart';
import 'features/transactions/transactions_screen.dart';
import 'providers/app_state_provider.dart';

class LankaSpendApp extends StatefulWidget {
  const LankaSpendApp({super.key});

  @override
  State<LankaSpendApp> createState() => _LankaSpendAppState();
}

class _LankaSpendAppState extends State<LankaSpendApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      context.read<AppStateProvider>().lockIfConfigured();
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppStateProvider>();

    return MaterialApp(
      title: 'LankaSpend',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: appState.themeMode,
      home: !appState.loaded
          ? const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            )
          : !appState.onboardingDone
              ? const OnboardingScreen()
              : appState.isLocked
                  ? const AppLockScreen()
                  : const _MainShell(),
    );
  }
}

class _MainShell extends StatelessWidget {
  const _MainShell();

  static const List<Widget> _screens = [
    HomeScreen(),
    TransactionsScreen(),
    AnalyticsScreen(),
    BudgetsGoalsScreen(),
    SettingsScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppStateProvider>();
    final idx = appState.selectedNavIndex;

    return Scaffold(
      body: IndexedStack(
        index: idx,
        children: _screens,
      ),
      floatingActionButton: idx == 0 || idx == 1
          ? FloatingActionButton(
              tooltip: 'Quick Add Entry',
              onPressed: () => QuickEntrySheet.show(context),
              child: const Icon(Icons.add_rounded, size: 28),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: idx,
        onDestinationSelected: appState.setNavIndex,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long_rounded),
            label: 'Activity',
          ),
          NavigationDestination(
            icon: Icon(Icons.pie_chart_outline_rounded),
            selectedIcon: Icon(Icons.pie_chart_rounded),
            label: 'Analytics',
          ),
          NavigationDestination(
            icon: Icon(Icons.savings_outlined),
            selectedIcon: Icon(Icons.savings_rounded),
            label: 'Budgets',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings_rounded),
            label: 'SMS Lab',
          ),
        ],
      ),
    );
  }
}
