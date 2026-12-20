import 'method_channel_capture.dart';

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:smart_expense_ai/models/expense.dart';
import 'package:smart_expense_ai/providers/expense_provider.dart';
import 'package:smart_expense_ai/providers/rules_provider.dart';
import 'package:smart_expense_ai/services/classifier_service.dart';
import 'package:smart_expense_ai/services/storage_service.dart';

import 'models.dart';
import 'notification_capture_service.dart';
import 'wallet_notification_parser.dart';

const defaultWallets = {
  'com.google.android.apps.walletnfcrel': 'Google Wallet',
  'com.samsung.android.spay': 'Samsung Wallet',
};
const walletStorageKey = 'wallet_capture_v1';

class CaptureProvider extends ChangeNotifier {
  CaptureProvider({
    required this.featureEnabled,
    required this.service,
    required this.expenses,
    required this.rules,
    required this.storage,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;
  final bool featureEnabled;
  final NotificationCaptureService service;
  final ExpenseProvider expenses;
  final RulesProvider rules;
  final StorageService storage;
  final DateTime Function() _clock;
  final _parser = WalletNotificationParser();
  bool enabled = false,
      paused = false,
      autoAddEnabled = true,
      granted = false,
      connected = false;
  bool get active => featureEnabled && enabled && !paused && granted;
  bool failed = false;
  int queued = 0;
  final _packages = defaultWallets.keys.toSet();
  Set<String> get packages => Set.unmodifiable(_packages);
  final _allowed = defaultWallets.keys.toSet();
  Set<String> get allowlist => Set.unmodifiable(_allowed);
  final _rates = {'EUR': 11.0, 'USD': 10.0};
  Map<String, double> get rates => Map.unmodifiable(_rates);
  final _events = <String, CapturedPayment>{};
  final _byExpense = <String, CapturedPayment>{};
  List<CapturedPayment> get items =>
      List.unmodifiable(_events.values.toList().reversed);
  CapturedPayment? forExpense(String id) => _byExpense[id];
  final ignored = <String, int>{};

  Future<void> _work = Future.value();
  bool _closed = false;
  @override
  void dispose() {
    _closed = true;
    super.dispose();
  }

  // Serialize lifecycle, timer and user actions, including preference writes.
  int _generation = 0;
  String? _owner;
  String get _key =>
      _owner == null ? walletStorageKey : '$walletStorageKey:$_owner';
  bool _ready = true;

  Future<void> switchProfile(String? user) async {
    final generation = ++_generation;
    _ready = false;
    await _work;
    if (_closed || generation != _generation) return;
    _owner = user;
    _events.clear();
    _byExpense.clear();
    ignored.clear();
    _allowed
      ..clear()
      ..addAll(defaultWallets.keys);
    _packages
      ..clear()
      ..addAll(defaultWallets.keys);
    _rates
      ..clear()
      ..addAll({'EUR': 11.0, 'USD': 10.0});
    enabled = paused = granted = connected = failed = false;
    autoAddEnabled = true;
    queued = 0;
    notifyListeners();
    try {
      if (service is MethodChannelNotificationCaptureService) {
        await MethodChannelNotificationCaptureService.channel
            .invokeMethod<void>('selectProfile', user);
      }
    } catch (_) {
      if (!_closed && generation == _generation) {
        failed = true;
        notifyListeners();
      }
      return;
    }
    if (_closed ||
        generation != _generation ||
        user == null ||
        expenses.userId != user) {
      return;
    }
    _ready = true;
    await initialize();
  }

  Future<void> eraseProfile(String user) async {
    if (_owner != user) throw StateError('Profil indisponible');
    _ready = false;
    ++_generation;
    await _work;
    if (_owner != user) throw StateError('Profil modifié');
    if (service is MethodChannelNotificationCaptureService) {
      await MethodChannelNotificationCaptureService.channel.invokeMethod<void>(
        'eraseProfile',
      );
    }
    await switchProfile(null);
  }

  Future<void> _run(Future<void> Function() action) {
    final generation = _generation;
    if (!featureEnabled || !_ready) return Future.value();
    return _work = _work.then((_) async {
      if (_closed ||
          generation != _generation ||
          (_owner != null && expenses.userId != _owner)) {
        return;
      }
      failed = false;
      try {
        await action();
      } catch (_) {
        failed = true;
        connected = false;
      }
      if (!_closed) notifyListeners();
    });
  }

  Future<void> initialize() => _run(() async {
    final saved = await storage.loadString(_key);
    if (saved != null) {
      try {
        final map = jsonDecode(saved) as Map<String, dynamic>;
        final allowed = List<String>.from(map['allowlist']);
        final known = List<String>.from(map['packages']);
        final entries = (map['entries'] as List)
            .map((m) => CapturedPayment.fromJson(m))
            .toList();
        for (final key in _rates.keys) {
          final rate = map['rates'][key] as num;
          if (rate.isFinite && rate > 0) _rates[key] = rate.toDouble();
        }
        _packages.addAll(known);
        _allowed
          ..clear()
          ..addAll(allowed);
        paused = map['paused'] == true;
        autoAddEnabled = map['auto'] != false;
        for (final entry in entries) {
          _events[entry.eventKey] = entry;
        }
        enabled = map['enabled'] == true;
      } catch (_) {
        enabled = false;
        _events.clear();
      }
    }
    await _refresh(configure: true);
  });

  Future<void> _save() async {
    final cutoff = _clock().subtract(const Duration(days: 30));
    _events.removeWhere((_, item) => item.capturedAt.isBefore(cutoff));
    while (_events.length > 500) {
      _events.remove(_events.keys.first);
    }
    _byExpense.clear();
    for (final item in _events.values) {
      if (item.expenseId != null) _byExpense[item.expenseId!] = item;
    }
    await storage.saveString(
      _key,
      jsonEncode({
        'enabled': enabled,
        'paused': paused,
        'auto': autoAddEnabled,
        'rates': _rates,
        'packages': _packages.toList(),
        'allowlist': _allowed.toList(),
        'entries': _events.values.map((e) => e.toJson()).toList(),
      }),
    );
  }

  Future<void> configure({
    bool? enable,
    bool? pause,
    bool? auto,
    String? package,
    bool allow = true,
    String? currency,
    double? rate,
  }) => _run(() async {
    enabled = enable ?? enabled;
    paused = pause ?? paused;
    autoAddEnabled = auto ?? autoAddEnabled;
    if (package != null) {
      _packages.add(package);
      if (allow) {
        _allowed.add(package);
      } else {
        _allowed.remove(package);
      }
    }
    if (currency != null &&
        _rates.containsKey(currency) &&
        rate != null &&
        rate.isFinite &&
        rate > 0) {
      _rates[currency] = rate;
    }
    await _refresh(configure: true);
  });
  Future<void> sync() => _run(() => _refresh(configure: false));
  Future<void> _refresh({required bool configure}) async {
    final previous = granted;
    granted = await service.isAccessGranted();
    if (!granted && enabled) {
      enabled = false;
      configure = true;
    }
    if (configure || previous != granted) {
      await service.setConfig(enabled: active, allowlist: _allowed.toList());
    }
    connected = granted && await service.isConnected();
    queued = await service.queueSize();
    if (active && queued > 0) {
      final batch = await service.drainQueue();
      for (final raw in batch) {
        if (!_allowed.contains(raw.package) &&
            !(kDebugMode && raw.package == 'com.android.shell')) {
          continue;
        }
        final result = _parser.parse(raw);
        if (result.event == null) {
          ignored.update(result.reason!, (n) => n + 1, ifAbsent: () => 1);
          continue;
        }
        if (_owner != null && expenses.userId != _owner) return;
        _import(result.event!);
      }
      queued = 0;
    }
    await _save();
  }

  double mad(PaymentEvent e) =>
      double.parse((e.amount * (_rates[e.currency] ?? 1)).toStringAsFixed(2));
  Expense draft(PaymentEvent e) {
    final name = e.merchant.isEmpty ? 'Paiement Wallet' : e.merchant;
    return Expense(
      id: '${DateTime.now().microsecondsSinceEpoch}-${_events.length}',
      description: name,
      amountMad: mad(e),
      date: e.time,
      category: classify(name, rules.rules).category,
    );
  }

  void _import(PaymentEvent e) {
    if (_events.containsKey(e.eventKey)) return;
    final amount = mad(e);
    if (!amount.isFinite || amount <= 0) return;
    bool close(DateTime time) =>
        time.difference(e.time).abs() <= const Duration(minutes: 10);
    final duplicate =
        expenses.all.any(
          (x) => (x.amountMad - amount).abs() <= .010000001 && close(x.date),
        ) ||
        _events.values.any(
          (x) =>
              x.event.eventKey.substring(0, x.eventKey.lastIndexOf(':')) ==
                  e.eventKey.substring(0, e.eventKey.lastIndexOf(':')) &&
              x.event.amount == e.amount &&
              x.event.currency == e.currency &&
              x.event.type == e.type &&
              close(x.event.time),
        );
    final auto =
        !duplicate &&
        autoAddEnabled &&
        e.type == PaymentEventType.payment &&
        e.currency == 'MAD';
    final expense = auto ? draft(e) : null;
    if (expense != null) expenses.add(expense);
    _events[e.eventKey] = CapturedPayment(
      e,
      duplicate
          ? CaptureStatus.duplicate
          : auto
          ? CaptureStatus.autoAdded
          : CaptureStatus.pendingReview,
      _clock(),
      expenseId: expense?.id,
    );
  }

  Future<void> review(
    CapturedPayment item, {
    bool reject = false,
    Expense? edited,
  }) => _run(() async {
    if (_events[item.eventKey] != item || item.reviewed) return;
    final id = item.expenseId;
    final expense = edited ?? draft(item.event);
    if (reject) {
      if (id != null) expenses.delete(id);
    } else if (id == null) {
      if (expense.amountMad > 100000) throw StateError('amount');
      expenses.add(expense);
    } else if (edited != null) {
      expenses.update(edited);
    }
    _events[item.eventKey] = CapturedPayment(
      item.event,
      reject ? CaptureStatus.rejected : CaptureStatus.accepted,
      item.capturedAt,
      expenseId: reject ? null : id ?? expense.id,
      reviewed: true,
    );
    await _save();
  });

  Future<void> clearAll() => _run(() async {
    await service.clearAll();
    queued = 0;
    _events.clear();
    ignored.clear();
    await _save();
  });
}
