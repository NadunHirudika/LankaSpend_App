class AppConstants {
  AppConstants._();

  static const String appName = 'LankaSpend';
  static const String defaultCurrencySymbol = 'Rs.';
  static const String defaultCurrencyCode = 'LKR';

  static const String smsMethodChannel = 'com.lankaspend.app/sms_bridge';
  static const String smsEventChannel = 'com.lankaspend.app/sms_events';

  // SharedPreferences keys
  static const String prefThemeMode = 'theme_mode';
  static const String prefOnboardingDone = 'onboarding_done';
  static const String prefSmsAutoTrack = 'sms_auto_track';
  static const String prefBiometricEnabled = 'biometric_enabled';
  static const String prefPinHash = 'pin_hash';
  static const String prefCurrencySymbol = 'currency_symbol';
  static const String prefDailyBudgetOverride = 'daily_budget_override';
  static const String prefShowDecimals = 'show_decimals';
  static const String prefAutoBackupEnabled = 'auto_backup_enabled';
  static const String prefLastBackupAt = 'last_backup_at';
  static const String prefLastBackupKind = 'last_backup_kind';
  static const String prefLastBackupCount = 'last_backup_count';

  // Auto-backup file name stored inside app documents directory
  static const String autoBackupFileName = 'lankaspend_auto_backup.json';

  // Notification channel
  static const String notifChannelId = 'lankaspend_sms_tx';
  static const String notifChannelName = 'Bank SMS Transactions';
  static const String notifChannelDesc =
      'Notifications when LankaSpend auto-logs a bank SMS transaction.';
}
