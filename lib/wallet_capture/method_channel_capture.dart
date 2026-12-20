import 'package:flutter/services.dart';

import 'models.dart';
import 'notification_capture_service.dart';

class MethodChannelNotificationCaptureService
    implements NotificationCaptureService {
  static const channel = MethodChannel('finfloussi/wallet_capture');
  @override
  Future<bool> isAccessGranted() async =>
      await channel.invokeMethod<bool>('isAccessGranted') ?? false;
  @override
  Future<bool> isConnected() async =>
      await channel.invokeMethod<bool>('isConnected') ?? false;
  @override
  Future<void> openAccessSettings() =>
      channel.invokeMethod<void>('openAccessSettings');
  @override
  Future<void> setConfig({
    required bool enabled,
    required List<String> allowlist,
  }) => channel.invokeMethod<void>('setConfig', {
    'enabled': enabled,
    'allowlist': allowlist,
  });
  Future<List<RawNotification>> _read(String method) async {
    final rows = await channel.invokeListMethod<Map>(method) ?? [];
    return rows.map(RawNotification.fromMap).toList();
  }

  @override
  Future<List<RawNotification>> drainQueue() => _read('drainQueue');
  @override
  Future<int> queueSize() async =>
      await channel.invokeMethod<int>('queueSize') ?? 0;
  @override
  Future<void> startLearnMode(int minutes) => channel.invokeMethod<void>(
    'startLearnMode',
    {'minutes': minutes.clamp(1, 5)},
  );
  @override
  Future<void> stopLearnMode() => channel.invokeMethod<void>('stopLearnMode');
  @override
  Future<List<RawNotification>> getLearnBuffer() => _read('getLearnBuffer');
  @override
  Future<void> clearAll() => channel.invokeMethod<void>('clearAll');
}
