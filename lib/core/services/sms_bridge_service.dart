import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

import '../constants/app_constants.dart';

class RawSmsMessage {
  final String sender;
  final String body;
  final DateTime timestamp;

  const RawSmsMessage({
    required this.sender,
    required this.body,
    required this.timestamp,
  });

  factory RawSmsMessage.fromMap(Map<dynamic, dynamic> map) {
    final ts = (map['timestamp'] as num?)?.toInt() ??
        DateTime.now().millisecondsSinceEpoch;
    return RawSmsMessage(
      sender: (map['sender'] as String?) ?? 'UNKNOWN',
      body: (map['body'] as String?) ?? '',
      timestamp: DateTime.fromMillisecondsSinceEpoch(ts),
    );
  }
}

/// Dart interface to the native Kotlin SMS bridge (`MethodChannel` + `EventChannel`).
class SmsBridgeService {
  SmsBridgeService._();
  static final SmsBridgeService instance = SmsBridgeService._();

  static const MethodChannel _methodChannel =
      MethodChannel(AppConstants.smsMethodChannel);
  static const EventChannel _eventChannel =
      EventChannel(AppConstants.smsEventChannel);

  Stream<RawSmsMessage>? _incomingStream;

  bool get isSupported => Platform.isAndroid;

  Future<bool> hasPermissions() async {
    if (!isSupported) return false;
    try {
      final granted = await _methodChannel.invokeMethod<bool>('hasSmsPermissions');
      return granted ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> requestPermissions() async {
    if (!isSupported) return false;
    try {
      final granted =
          await _methodChannel.invokeMethod<bool>('requestSmsPermissions');
      return granted ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<List<RawSmsMessage>> scanPastSms({int days = 30, int limit = 500}) async {
    if (!isSupported) return [];
    try {
      final rawList = await _methodChannel.invokeMethod<List<dynamic>>(
        'scanPastSms',
        {'days': days, 'limit': limit},
      );
      if (rawList == null) return [];
      return rawList
          .whereType<Map<dynamic, dynamic>>()
          .map(RawSmsMessage.fromMap)
          .where((m) => m.body.trim().isNotEmpty)
          .toList();
    } on MissingPluginException {
      return [];
    } on PlatformException {
      return [];
    }
  }

  Future<List<RawSmsMessage>> drainPendingSms() async {
    if (!isSupported) return [];
    try {
      final rawList =
          await _methodChannel.invokeMethod<List<dynamic>>('drainPendingSms');
      if (rawList == null) return [];
      return rawList
          .whereType<Map<dynamic, dynamic>>()
          .map(RawSmsMessage.fromMap)
          .where((m) => m.body.trim().isNotEmpty)
          .toList();
    } on MissingPluginException {
      return [];
    } on PlatformException {
      return [];
    }
  }

  Stream<RawSmsMessage> get incomingSmsStream {
    if (!isSupported) return const Stream.empty();
    _incomingStream ??= _eventChannel
        .receiveBroadcastStream()
        .where((event) => event is Map)
        .map((event) => RawSmsMessage.fromMap(event as Map<dynamic, dynamic>));
    return _incomingStream!;
  }
}
