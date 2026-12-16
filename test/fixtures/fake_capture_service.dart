import 'package:smart_expense_ai/wallet_capture/models.dart';
import 'package:smart_expense_ai/wallet_capture/notification_capture_service.dart';

class FakeNotificationCaptureService implements NotificationCaptureService {
  bool granted = true, connected = true, enabled = false, learning = false;
  int drains = 0;
  List<String> packages = [];
  final queue = <RawNotification>[], buffer = <RawNotification>[];
  @override
  Future<bool> isAccessGranted() async => granted;
  @override
  Future<bool> isConnected() async => connected;
  @override
  Future<void> openAccessSettings() async {}
  @override
  Future<void> setConfig({
    required bool enabled,
    required List<String> allowlist,
  }) async {
    this.enabled = enabled;
    packages = allowlist;
    if (!enabled) {
      await stopLearnMode();
    }
  }

  @override
  Future<List<RawNotification>> drainQueue() async {
    drains++;
    final result = queue.toList();
    queue.clear();
    return result;
  }

  @override
  Future<int> queueSize() async => queue.length;
  @override
  Future<void> startLearnMode(int minutes) async {
    learning = enabled;
  }

  @override
  Future<void> stopLearnMode() async {
    learning = false;
    buffer.clear();
  }

  @override
  Future<List<RawNotification>> getLearnBuffer() async => buffer.toList();
  @override
  Future<void> clearAll() async {
    queue.clear();
    await stopLearnMode();
  }
}
