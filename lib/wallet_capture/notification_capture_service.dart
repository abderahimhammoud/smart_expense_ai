import 'models.dart';

abstract interface class NotificationCaptureService {
  Future<bool> isAccessGranted();
  Future<bool> isConnected();
  Future<void> openAccessSettings();
  Future<void> setConfig({
    required bool enabled,
    required List<String> allowlist,
  });
  Future<List<RawNotification>> drainQueue();
  Future<int> queueSize();
  Future<void> startLearnMode(int minutes);
  Future<void> stopLearnMode();
  Future<List<RawNotification>> getLearnBuffer();
  Future<void> clearAll();
}
