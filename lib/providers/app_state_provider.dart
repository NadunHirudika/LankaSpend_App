import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants/app_constants.dart';
import '../core/services/biometric_service.dart';

class AppStateProvider extends ChangeNotifier {
  ThemeMode _themeMode = ThemeMode.dark;
  bool _onboardingDone = false;
  bool _smsAutoTrack = true;
  bool _biometricEnabled = false;
  String? _pinHash;
  bool _isLocked = false;
  String _currencySymbol = AppConstants.defaultCurrencySymbol;
  bool _showDecimals = true;
  int _selectedNavIndex = 0;
  bool _loaded = false;

  ThemeMode get themeMode => _themeMode;
  bool get onboardingDone => _onboardingDone;
  bool get smsAutoTrack => _smsAutoTrack;
  bool get biometricEnabled => _biometricEnabled;
  bool get hasPin => _pinHash != null && _pinHash!.isNotEmpty;
  bool get isLocked => _isLocked;
  String get currencySymbol => _currencySymbol;
  bool get showDecimals => _showDecimals;
  int get selectedNavIndex => _selectedNavIndex;
  bool get loaded => _loaded;
  bool get isLockConfigured => _biometricEnabled || hasPin;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final themeStr = prefs.getString(AppConstants.prefThemeMode) ?? 'dark';
    _themeMode = switch (themeStr) {
      'light' => ThemeMode.light,
      'system' => ThemeMode.system,
      _ => ThemeMode.dark,
    };
    _onboardingDone = prefs.getBool(AppConstants.prefOnboardingDone) ?? false;
    _smsAutoTrack = prefs.getBool(AppConstants.prefSmsAutoTrack) ?? true;
    _biometricEnabled =
        prefs.getBool(AppConstants.prefBiometricEnabled) ?? false;
    _pinHash = prefs.getString(AppConstants.prefPinHash);
    _currencySymbol =
        prefs.getString(AppConstants.prefCurrencySymbol) ??
        AppConstants.defaultCurrencySymbol;
    _showDecimals = prefs.getBool(AppConstants.prefShowDecimals) ?? true;
    _isLocked = _biometricEnabled || hasPin;
    _loaded = true;
    notifyListeners();
  }

  void setNavIndex(int index) {
    if (_selectedNavIndex == index) return;
    _selectedNavIndex = index;
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppConstants.prefThemeMode, mode.name);
  }

  Future<void> completeOnboarding() async {
    _onboardingDone = true;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AppConstants.prefOnboardingDone, true);
  }

  Future<void> setSmsAutoTrack(bool enabled) async {
    _smsAutoTrack = enabled;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AppConstants.prefSmsAutoTrack, enabled);
  }

  Future<void> setCurrencyFormat({
    required String symbol,
    required bool showDecimals,
  }) async {
    _currencySymbol = symbol;
    _showDecimals = showDecimals;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppConstants.prefCurrencySymbol, symbol);
    await prefs.setBool(AppConstants.prefShowDecimals, showDecimals);
  }

  Future<void> setBiometricEnabled(bool enabled) async {
    _biometricEnabled = enabled;
    if (!enabled && !hasPin) {
      _isLocked = false;
    }
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AppConstants.prefBiometricEnabled, enabled);
  }

  Future<void> setPin(String pin) async {
    final hash = BiometricService.hashPin(pin);
    _pinHash = hash;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppConstants.prefPinHash, hash);
  }

  Future<void> clearPin() async {
    _pinHash = null;
    if (!_biometricEnabled) _isLocked = false;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(AppConstants.prefPinHash);
  }

  bool verifyPin(String pin) {
    if (_pinHash == null) return false;
    final match = BiometricService.hashPin(pin) == _pinHash;
    if (match) {
      _isLocked = false;
      notifyListeners();
    }
    return match;
  }

  void unlock() {
    _isLocked = false;
    notifyListeners();
  }

  void lockIfConfigured() {
    if (isLockConfigured && !_isLocked) {
      _isLocked = true;
      notifyListeners();
    }
  }
}
