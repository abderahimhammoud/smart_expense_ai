import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:smart_expense_ai/models/expense.dart';
import 'package:smart_expense_ai/providers/expense_provider.dart';
import 'package:smart_expense_ai/providers/rules_provider.dart';
import 'package:smart_expense_ai/services/classifier_service.dart';
import 'package:smart_expense_ai/services/storage_service.dart';
import 'package:smart_expense_ai/photo_expense/extraction.dart';
import 'package:smart_expense_ai/photo_expense/ocr.dart';
import 'package:smart_expense_ai/wallet_capture/capture_provider.dart';

enum ScanStatus { autoSaved, needsReview, confirmed }

enum ScanSource { camera, gallery }

enum ScanFailure { denied, unavailable, empty, failed }

class ScanMeta {
  ScanMeta(
    this.expenseId,
    this.status,
    this.confidence,
    this.documentType,
    this.source,
    this.createdAt,
    this.key,
  );
  final String expenseId, key;
  ScanStatus status;
  final double confidence;
  final DocumentType documentType;
  final ScanSource source;
  final DateTime createdAt;
  Map<String, dynamic> toJson() => {
    'id': expenseId,
    'status': status.name,
    'confidence': confidence,
    'type': documentType.name,
    'source': source.name,
    'created': createdAt.toIso8601String(),
    'key': key,
  };
  factory ScanMeta.read(Map m) => ScanMeta(
    m['id'],
    ScanStatus.values.byName(m['status']),
    (m['confidence'] as num).toDouble(),
    DocumentType.values.byName(m['type']),
    ScanSource.values.byName(m['source']),
    DateTime.parse(m['created']),
    m['key'],
  );
}

abstract interface class PhotoFiles {
  Future<void> keep(String path, String id);
  Future<void> prune(Set<String> ids);
  Future<void> release(String path);
}

bool shouldSave(
  double confidence,
  double amount,
  String currency, {
  bool duplicate = false,
  bool autoSave = true,
}) =>
    autoSave &&
    confidence >= .8 &&
    amount >= .5 &&
    amount <= 50000 &&
    !duplicate &&
    currency == 'MAD';

bool similar(String a, String b) {
  a = normalize(a);
  b = normalize(b);
  final length = max(a.length, b.length);
  if (length == 0 || (a.length - b.length).abs() > .2 * length) return false;
  var prev = List.generate(b.length + 1, (j) => j);
  for (var i = 1; i <= a.length; i++) {
    final next = [i];
    for (var j = 1; j <= b.length; j++) {
      next.add(
        min(
          min(next.last, prev[j]) + 1,
          prev[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1),
        ),
      );
    }
    prev = next;
  }
  return prev.last <= .2 * length;
}

String _day(DateTime d) => d.toIso8601String().split('T').first;
String scanKey(Expense e) {
  final text = [
    normalize(e.description),
    e.amountMad.toStringAsFixed(2),
    _day(e.date),
  ].join('|');
  return utf8
      .encode(text)
      .fold<int>(2166136261, (v, c) => ((v ^ c) * 16777619) & 0xffffffff)
      .toRadixString(16);
}

class ScanResult {
  ScanResult(
    this.expense,
    this.meta,
    this.extraction,
    this.text,
    this.duplicate,
    this.path,
  );
  final Expense expense;
  final ScanMeta meta;
  final ExtractionResult extraction;
  final String text, path;
  final bool duplicate;
}

class PhotoExpenseProvider extends ChangeNotifier {
  PhotoExpenseProvider({
    required this.enabled,
    required this.expenses,
    required this.rules,
    required this.storage,
    required this.picker,
    required this.ocr,
    required this.files,
    this.wallet,
    this.clock = DateTime.now,
  });
  final bool enabled;
  final ExpenseProvider expenses;
  final RulesProvider rules;
  final StorageService storage;
  final ImageSourceService picker;
  final TextRecognizerService ocr;
  final PhotoFiles files;
  final CaptureProvider? wallet;
  final DateTime Function() clock;
  static const storageKey = 'photo_expense_v1';
  final _history = <String, ScanMeta>{};
  ScanMeta? meta(String id) => _history[id];
  bool busy = false, autoSave = true, keepPhoto = false;
  final _rates = {'EUR': 11.0, 'USD': 10.0};
  Map<String, double> get rates => wallet?.rates ?? Map.unmodifiable(_rates);
  ScanFailure? error;
  ScanSource? pending;
  Future<void> _writes = Future.value();

  Future<void> initialize() async {
    if (!enabled) return;
    final raw = await storage.loadString(storageKey);
    if (raw != null) {
      try {
        final data = jsonDecode(raw);
        autoSave = data['auto'] ?? true;
        keepPhoto = data['keep'] ?? false;
        pending = data['pending'] == null
            ? null
            : ScanSource.values.byName(data['pending']);
        for (final k in _rates.keys) {
          final v = data['rates']?[k];
          if (v is num && v.isFinite && v > 0) _rates[k] = v.toDouble();
        }
        for (final m in data['history']) {
          final entry = ScanMeta.read(m);
          _history[entry.expenseId] = entry;
        }
      } catch (_) {
        _history.clear();
      }
    }
    storage.onClearScans = clear;
    expenses.addListener(_changed);
    await _prune(force: true);
  }

  @override
  void dispose() {
    if (storage.onClearScans == clear) storage.onClearScans = null;
    expenses.removeListener(_changed);
    super.dispose();
  }

  Future<void> _persist() {
    final data = jsonEncode({
      'auto': autoSave,
      'keep': keepPhoto,
      'rates': _rates,
      'pending': pending?.name,
      'history': _history.values.map((v) => v.toJson()).toList(),
    });
    return _writes = _writes
        .catchError((Object _) {})
        .then((_) => storage.saveString(storageKey, data));
  }

  Future<void> configure({
    bool? auto,
    bool? keep,
    String? currency,
    double? rate,
  }) async {
    autoSave = auto ?? autoSave;
    keepPhoto = keep ?? keepPhoto;
    if (currency != null && rate != null && rate.isFinite && rate > 0) {
      _rates[currency] = rate;
      await wallet?.configure(currency: currency, rate: rate);
    }
    notifyListeners();
    await _persist();
  }

  void _changed() => unawaited(_prune());
  Future<void> _prune({bool force = false}) async {
    final ids = expenses.all.map((e) => e.id).toSet();
    final before = _history.length;
    _history.removeWhere(
      (k, v) =>
          !ids.contains(k) ||
          clock().difference(v.createdAt) > const Duration(days: 60),
    );
    while (_history.length > 300) {
      _history.remove(_history.keys.first);
    }
    if (force || before != _history.length) {
      notifyListeners();
      await _persist();
      await files.prune(_history.keys.toSet());
    }
  }

  Future<void> clear() async {
    _history.clear();
    pending = null;
    await _prune(force: true);
  }

  Future<void> confirm(String id) async {
    _history[id]?.status = ScanStatus.confirmed;
    notifyListeners();
    await _persist();
  }

  void undo(String id) => expenses.delete(id);

  Future<ScanResult?> scan(
    ScanSource source, {
    Future<String?> Function()? obtain,
  }) async {
    if (!enabled || busy) return null;
    busy = true;
    error = null;
    notifyListeners();
    String? path;
    var reviewing = false;
    try {
      pending = source;
      await _persist();
      path =
          await (obtain ??
              (source == ScanSource.camera
                  ? picker.pickFromCamera
                  : picker.pickFromGallery))();
      if (path == null) return null;
      final input = await ocr.recognize(path);
      if (input.rows.isEmpty) throw ScanFailure.empty;
      final now = clock();
      final r = ReceiptExtractor().extract(input, now);
      final amount = double.parse(
        ((r.amount ?? 0) * (rates[r.currency] ?? 1)).toStringAsFixed(2),
      );
      final name = r.merchant ?? r.description ?? '';
      final items = r.items.toList()
        ..sort((a, b) => b.length.compareTo(a.length));
      final category = classify(
        [name, ...items.take(3)].join(' '),
        rules.rules,
      ).category;
      final e = Expense(
        id: 'scan-${DateTime.now().microsecondsSinceEpoch}',
        description: name,
        amountMad: amount,
        date: r.date,
        category: category,
      );
      final key = scanKey(e);
      final duplicate =
          _history.values.any((v) => v.key == key) ||
          expenses.all.any(
            (x) =>
                _day(x.date) == _day(e.date) &&
                (x.amountMad - amount).abs() <= .010001 &&
                similar(x.description, name),
          );
      final save = shouldSave(
        r.confidence,
        amount,
        r.currency,
        duplicate: duplicate,
        autoSave:
            autoSave &&
            name.trim().length >= 3 &&
            name.length <= 100 &&
            !r.date.isAfter(DateTime(now.year, now.month, now.day)),
      );
      final meta = ScanMeta(
        e.id,
        save ? ScanStatus.autoSaved : ScanStatus.needsReview,
        r.confidence,
        r.documentType,
        source,
        now,
        key,
      );
      final result = ScanResult(
        e,
        meta,
        r,
        input.rows.map((l) => l.text).join('\n'),
        duplicate,
        path,
      );
      if (save) {
        await _add(result, e);
      } else {
        reviewing = true;
      }
      return result;
    } on ScanFailure catch (f) {
      error = f;
    } catch (_) {
      error = ScanFailure.failed;
    } finally {
      pending = null;
      try {
        await _persist();
        if (!reviewing && path != null) await files.release(path);
      } finally {
        busy = false;
        notifyListeners();
      }
    }
    return null;
  }

  Future<void> finish(ScanResult r, Expense? edited) async {
    try {
      if (edited != null && r.meta.status == ScanStatus.needsReview) {
        r.meta.status = ScanStatus.confirmed;
        await _add(r, edited);
      }
    } finally {
      await files.release(r.path);
    }
  }

  Future<void> _add(ScanResult r, Expense e) async {
    if (keepPhoto) await files.keep(r.path, e.id);
    _history[e.id] = r.meta;
    expenses.add(e);
    await _persist();
    notifyListeners();
  }
}
