import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';

import '../language.dart';
import '../models/expense.dart';
import '../services/storage_service.dart';
import '../utils/formatters.dart';
import '../utils/input_normalization.dart';
import '../coach/models.dart';
import 'expense_provider.dart';

class MonthlyBill {
  const MonthlyBill(
    this.id,
    this.name,
    this.amount,
    this.category,
    this.first, {
    this.skipped = const {},
  });
  final String id, name, category;
  final double amount;
  final DateTime first;
  final Set<String> skipped;

  DateTime due(DateTime month) => DateTime(
    month.year,
    month.month,
    first.day.clamp(1, DateTime(month.year, month.month + 1, 0).day),
  );
  String paymentId(DateTime day) => 'bill-$id-${monthKey(day)}';
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'amount': amount,
    'category': category,
    'first': first.toIso8601String(),
    'skipped': skipped.toList(),
  };
  factory MonthlyBill.fromJson(Map<String, dynamic> data) => MonthlyBill(
    data['id'],
    data['name'],
    (data['amount'] as num).toDouble(),
    data['category'],
    DateTime.parse(data['first']),
    skipped: Set<String>.from(data['skipped'] ?? []),
  );
}

class BillDue {
  const BillDue(this.bill, this.date);
  final MonthlyBill bill;
  final DateTime date;
  String get id => bill.paymentId(date);
  int daysFrom(DateTime day) => DateTime.utc(
    date.year,
    date.month,
    date.day,
  ).difference(DateTime.utc(day.year, day.month, day.day)).inDays;
}

class RecurringProvider extends ChangeNotifier with WidgetsBindingObserver {
  RecurringProvider(
    this.expenses,
    this.storage,
    this.language, {
    this.clock = DateTime.now,
  }) {
    WidgetsBinding.instance.addObserver(this);
    expenses.addListener(_changed);
    language.addListener(_schedule);
    _changed();
  }
  final ExpenseProvider expenses;
  final StorageService storage;
  final AppLanguage language;
  final DateTime Function() clock;
  static const channel = MethodChannel('finfloussi/bills');
  bool get android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  String? _owner;
  int _generation = 0;
  bool ready = false,
      failed = false,
      busy = false,
      notifications = false,
      notificationError = false;
  List<MonthlyBill> _plans = [];
  List<BillDue> _next = [];
  List<BillDue> get upcoming => List.unmodifiable(_next);
  DateTime get today => DateUtils.dateOnly(clock());
  Timer? _timer;
  Future<void> _writes = Future.value();
  Future<void> get saved => _writes;
  bool _disposed = false;

  void _changed() {
    final user = expenses.userId;
    if (user != _owner) {
      _owner = user;
      _generation++;
      _links = {};
      _plans = [];
      _next = [];
      ready = failed = busy = notifications = notificationError = false;
      _timer?.cancel();
      _schedule();
      notifyListeners();
      if (user != null) unawaited(load());
    } else if (ready) {
      _refresh();
    }
  }

  Future<void> load() async {
    final owner = _owner;
    if (owner == null) return;
    final generation = ++_generation;
    try {
      await _writes;
      final raw = await storage.loadString('monthly_bills_v1:$owner');
      if (generation != _generation) return;
      final data = jsonDecode(raw ?? '{}') as Map;
      _plans = [
        for (final item in data['plans'] ?? []) MonthlyBill.fromJson(item),
      ];
      _links = Map<String, String>.from(data['links'] ?? {});
      notifications = data['alerts'] == true;
      ready = true;
      failed = false;
      _refresh();
    } catch (_) {
      if (generation != _generation) return;
      failed = true;
      notifyListeners();
    }
  }

  Map<String, String> _links = {};
  bool _samePayment(BillDue due, Expense e) =>
      !e.id.startsWith('bill-') &&
      monthKey(e.date) == monthKey(due.date) &&
      (e.amountMad * 100).round() == (due.bill.amount * 100).round();

  List<Expense> candidates(BillDue due) => expenses.all
      .where(
        (e) =>
            _samePayment(due, e) &&
            !_links.entries.any(
              (link) => link.value == e.id && _payments.contains(link.key),
            ) &&
            (e.category == due.bill.category ||
                normalizeSearch(e.description) ==
                    normalizeSearch(due.bill.name)),
      )
      .toList();

  Future<void> link(BillDue due, Expense expense) => _change(() async {
    if (!_next.any((item) => item.bill == due.bill && item.id == due.id) ||
        !candidates(due).any(
          (e) =>
              e.id == expense.id &&
              e.description == expense.description &&
              e.date == expense.date,
        )) {
      throw StateError('Paiement modifié');
    }
    final links = Map.of(_links)..removeWhere((_, id) => id == expense.id);
    links[due.id] = expense.id;
    await _save(_plans, notifications, links: links);
  });

  Set<String> _payments = {};
  bool _open(MonthlyBill bill, DateTime day) =>
      !day.isBefore(bill.first) &&
      !bill.skipped.contains(monthKey(day)) &&
      !_payments.contains(bill.paymentId(day));

  // Include missed months until the user records or skips each one.
  double get outstanding => _next
      .where((e) => !e.date.isAfter(DateTime(today.year, today.month + 1, 0)))
      .fold<double>(0, (sum, e) => sum + e.bill.amount);

  // A matching monthly plan supersedes the older shared Coach estimate.
  List<FixedCost> otherCosts(List<FixedCost> costs) {
    final names = _plans
        .where(
          (p) => !p.first.isAfter(DateTime(today.year, today.month + 1, 0)),
        )
        .map((p) => normalizeSearch(p.name))
        .toSet();
    return costs
        .where((c) => !names.contains(normalizeSearch(c.name)))
        .toList();
  }

  void _refresh() {
    _payments = expenses.all
        .where((e) => e.id.startsWith('bill-'))
        .map((e) => e.id)
        .toSet();
    if (_links.isNotEmpty) {
      final byId = {for (final e in expenses.all) e.id: e};
      for (final link in _links.entries) {
        final e = byId[link.value];
        if (e != null &&
            _plans.any(
              (p) =>
                  p.paymentId(e.date) == link.key &&
                  _samePayment(BillDue(p, e.date), e),
            )) {
          _payments.add(link.key);
        }
      }
    }
    final now = clock();
    _next = [];
    for (final plan in _plans) {
      var day = plan.first;
      while (!_open(plan, day)) {
        day = plan.due(DateTime(day.year, day.month + 1));
      }
      _next.add(BillDue(plan, day));
      for (
        var m = DateTime(day.year, day.month + 1);
        !m.isAfter(now);
        m = DateTime(m.year, m.month + 1)
      ) {
        final due = plan.due(m);
        if (_open(plan, due)) _next.add(BillDue(plan, due));
      }
    }
    _next.sort((a, b) => a.date.compareTo(b.date));
    _timer?.cancel();
    _timer = Timer(
      DateTime(now.year, now.month, now.day + 1).difference(now),
      _refresh,
    );
    _schedule();
    notifyListeners();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && ready) _refresh();
  }

  Future<void> _change(Future<void> Function() action) async {
    if (busy || !ready || !expenses.loaded || _owner == null) {
      throw StateError('Session terminée');
    }
    final generation = _generation;
    busy = true;
    notifyListeners();
    try {
      await action();
    } finally {
      if (generation == _generation) {
        busy = false;
        notifyListeners();
      }
    }
  }

  Future<void> _save(
    List<MonthlyBill> plans,
    bool alerts, {
    Map<String, String>? links,
  }) async {
    final generation = _generation;
    final key = 'monthly_bills_v1:$_owner';
    final retained = Map.of(links ?? _links)
      ..removeWhere(
        (id, _) => !plans.any((p) => id.startsWith('bill-${p.id}-')),
      );
    final data = jsonEncode({
      'plans': plans,
      'alerts': alerts,
      'links': retained,
    });
    final write = _writes.then((_) => storage.saveString(key, data));
    _writes = write.catchError((Object _) {});
    await write;
    if (generation != _generation) return;
    _links = retained;
    _plans = plans;
    notifications = alerts;
    _refresh();
  }

  Future<void> put(MonthlyBill plan) => _change(
    () => _save([..._plans.where((p) => p.id != plan.id), plan], notifications),
  );
  Future<void> remove(MonthlyBill plan) => _change(
    () => _save(_plans.where((p) => p != plan).toList(), notifications),
  );
  Future<void> skip(BillDue due) {
    final b = due.bill;
    if (!_next.any((e) => e.id == due.id && e.bill == b)) {
      throw StateError('Échéance modifiée');
    }
    return put(
      MonthlyBill(
        b.id,
        b.name,
        b.amount,
        b.category,
        b.first,
        skipped: {...b.skipped, monthKey(due.date)},
      ),
    );
  }

  Future<void> record(BillDue due) => _change(() async {
    if (!_next.any((e) => e.id == due.id && e.bill == due.bill)) {
      throw StateError('Échéance modifiée');
    }
    final bill = due.bill;
    await expenses.commit(
      after: Expense(
        id: due.id,
        description: bill.name,
        amountMad: bill.amount,
        category: bill.category,
        date: today,
      ),
    );
  });

  Future<void> enable(bool value) => _change(() async {
    final generation = _generation;
    if (value && await channel.invokeMethod<bool>('request') != true) {
      throw StateError('Notifications désactivées');
    }
    if (generation == _generation) await _save(_plans, value);
  });
  Future<void> clearProfile(String owner) async {
    if (_owner != owner || busy) throw StateError('Profil indisponible');
    await _writes;
    if (_owner != owner) throw StateError('Session terminée');
    _generation++;
    _links = {};
    _plans = [];
    notifications = false;
    _refresh();
  }

  // Only calendar days and generic localized copy cross the platform channel.
  List<int> reminderDates() {
    final now = today;
    final days = <int>{};
    for (final bill in _plans) {
      for (var i = 0; i <= 12; i++) {
        final due = bill.due(DateTime(now.year, now.month + i));
        if (!_open(bill, due)) continue;
        for (final lead in [3, 0]) {
          final d = DateTime(due.year, due.month, due.day - lead);
          if (!d.isBefore(now)) {
            days.add(d.year * 10000 + d.month * 100 + d.day);
          }
        }
      }
    }
    return days.toList()..sort();
  }

  int _revision = 0;
  Future<void> _schedule() async {
    if (!android) return;
    final revision = ++_revision;
    final tr = AppLocale(language.locale.languageCode).tr;
    var ok = true;
    try {
      ok =
          await channel.invokeMethod<bool>('schedule', {
            'dates': notifications && expenses.loaded
                ? reminderDates()
                : <int>[],
            'title': tr('Rappels de paiement'),
            'body': tr('Consultez vos échéances dans FinFloussi.'),
          }) ==
          true;
    } on Object {
      ok = false;
    }
    if (!_disposed &&
        revision == _revision &&
        notificationError != (notifications && !ok)) {
      notificationError = notifications && !ok;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _timer?.cancel();
    expenses.removeListener(_changed);
    language.removeListener(_schedule);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
