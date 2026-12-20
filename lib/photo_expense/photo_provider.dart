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

part 'smart_scan.dart';

enum ScanStatus { autoSaved, needsReview, confirmed }

enum ScanSource { camera, gallery }

enum ScanFailure {
  denied,
  unavailable,
  empty,
  failed,
  online,
  unsupported,
  noItems,
}

typedef ReceiptAnalysis = Future<Map<String, dynamic>> Function();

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

abstract interface class ScopedPhotos {
  PhotoFiles forAccount(String scope);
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
    this.path, {
    this.batch,
  });
  final SmartBatch? batch;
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
  }) {
    _account = expenses.userId;
    expenses.addListener(_changed);
  }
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
  final _pendingDeletes = <String, Object>{};

  // Keep the local receipt until the undo action expires.
  Future<void> retainForUndo(String id, Future<void> closed) async {
    if (!_history.containsKey(id)) return;
    final token = Object();
    _pendingDeletes[id] = token;
    final session = _session;
    await closed;
    if (!_valid(session) || _pendingDeletes[id] != token) return;
    _pendingDeletes.remove(id);
    await _prune();
  }

  ScanMeta? meta(String id) => _history[id];
  bool busy = false, autoSave = true, keepPhoto = false;
  final _rates = {'EUR': 11.0, 'USD': 10.0};
  Map<String, double> get rates => wallet?.rates ?? Map.unmodifiable(_rates);
  ScanFailure? error;
  ScanSource? pending;
  Future<void> _writes = Future.value();

  String? _account;
  Object _session = Object();
  ScanSource? _restored;
  bool _ready = false;
  Object? _operation;
  bool _disposed = false;
  Future<void>? _initializing;
  final _quick = Expando<bool>();
  final _owners = Expando<Object>();
  String get _scope => base64Url.encode(utf8.encode(_account!));
  String get _key => _account == null ? storageKey : '$storageKey.$_scope';
  PhotoFiles get _photos {
    final store = files;
    if (_account != null && store is ScopedPhotos) {
      return (store as ScopedPhotos).forAccount(_scope);
    }
    return store;
  }

  bool _valid(Object id) =>
      !_disposed && identical(id, _session) && _account == expenses.userId;

  Future<void> initialize() => _initializing ??= _load(_session);
  Future<void> _load(Object id) async {
    if (!enabled) return;
    await _writes.catchError((Object _) {});
    if (!_valid(id)) return;
    final raw = await storage.loadString(_key);
    if (!_valid(id)) return;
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
    // Ce marqueur sert uniquement à proposer une nouvelle sélection.
    final interrupted = pending;
    if (_account != null) pending = null;
    await _prune(force: true);
    if (!_valid(id)) return;
    _restored = interrupted;
    _ready = true;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _operation = null;
    if (storage.onClearScans == clear) storage.onClearScans = null;
    expenses.removeListener(_changed);
    super.dispose();
  }

  Future<void> _persist() {
    if (_disposed) return Future.value();
    final key = _key;
    final data = jsonEncode({
      'auto': autoSave,
      'keep': keepPhoto,
      'rates': _rates,
      'pending': pending?.name,
      'history': _history.values.map((v) => v.toJson()).toList(),
    });
    return _writes = _writes
        .catchError((Object _) {})
        .then((_) => storage.saveString(key, data));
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

  void _changed() {
    if (_account != expenses.userId) {
      if (pending != null && _ready) {
        pending = null;
        unawaited(_persist());
      }
      _account = expenses.userId;
      _pendingDeletes.clear();
      _session = Object();
      _initializing = null;
      _ready = false;
      _restored = null;
      _history.clear();
      _rates.addAll({'EUR': 11, 'USD': 10});
      autoSave = true;
      keepPhoto = false;
      pending = null;
      error = null;
      busy = false;
      _operation = null;
      notifyListeners();
      return;
    }
    if (_initializing != null) unawaited(_prune());
  }

  Future<void> _prune({bool force = false}) async {
    final ids = expenses.all.map((e) => e.id).toSet()
      ..addAll(_pendingDeletes.keys);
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
      final store = _photos;
      final ids = _history.keys.toSet();
      await _persist();
      await store.prune(ids);
    }
  }

  Future<void> clear() async {
    _pendingDeletes.clear();
    _restored = null;
    _session = Object();
    _operation = null;
    busy = false;
    error = null;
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
  }) => _scan(source, obtain: obtain);

  Future<ScanResult?> _scan(
    ScanSource source, {
    Future<String?> Function()? obtain,
    Future<bool> Function(String)? preview,
    ReceiptAnalysis? analyze,
  }) async {
    if (!enabled || busy || _disposed || !_ready) return null;
    final session = _session;
    final operation = _operation = Object();
    bool active() => _valid(session) && _operation == operation;
    busy = true;
    error = null;
    notifyListeners();
    String? path;
    ScanResult? reviewed;
    try {
      if (!active()) return null;
      _restored = null;
      pending = source;
      await _persist();
      if (!active()) return null;
      path =
          await (obtain ??
              (source == ScanSource.camera
                  ? picker.pickFromCamera
                  : picker.pickFromGallery))();
      if (!active() || path == null) return null;
      pending = null;
      await _persist();
      if (!active()) return null;
      if (preview != null && !await preview(path)) return null;
      if (!active()) return null;
      if (analyze != null) {
        try {
          final data = await analyze();
          if (!active()) return null;
          reviewed = _smartResult(data, source, path);
          _owners[reviewed] = operation;
        } on ScanFailure {
          rethrow;
        } catch (_) {
          throw ScanFailure.online;
        }
      } else {
        final input = await ocr.recognize(path);
        if (!active()) return null;
        if (input.rows.isEmpty) throw ScanFailure.empty;
        final now = clock();
        final r = ReceiptExtractor().extract(input, now);
        final rate = r.currency == 'MAD' ? 1.0 : rates[r.currency];
        final amount = rate == null || r.ambiguous
            ? 0.0
            : double.parse(((r.amount ?? 0) * rate).toStringAsFixed(2));
        final name = r.merchant ?? r.description ?? '';
        final category = classify(r.classificationText, rules.rules).category;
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
        final automatic = save && preview == null && _account == null;
        final meta = ScanMeta(
          e.id,
          automatic ? ScanStatus.autoSaved : ScanStatus.needsReview,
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
        _owners[result] = operation;
        if (save) _quick[result] = true;
        if (automatic) {
          await _add(result, e);
        } else {
          reviewed = result;
        }
        if (automatic && active()) return result;
      }
    } on ScanFailure catch (f) {
      if (active()) error = f;
    } catch (_) {
      if (active()) error = ScanFailure.failed;
    } finally {
      try {
        if (active()) {
          pending = null;
          await _persist();
        }
      } finally {
        try {
          if ((reviewed == null || !active()) && path != null) {
            await files.release(path);
          }
        } finally {
          if (active()) {
            busy = false;
            notifyListeners();
          }
        }
      }
    }
    if (!active()) return null;
    return reviewed;
  }

  Future<void> finish(ScanResult r, Expense? edited) async {
    if (_owners[r] == null) return;
    final current = owns(r);
    _owners[r] = null;
    try {
      if (current &&
          edited != null &&
          edited.id == r.expense.id &&
          r.meta.status == ScanStatus.needsReview) {
        r.meta.status = ScanStatus.confirmed;
        await _add(r, edited);
      }
    } finally {
      await files.release(r.path);
    }
  }

  Future<void> _add(ScanResult r, Expense e) async {
    final session = _session;
    final operation = _operation;
    final store = _photos;
    if (keepPhoto) await store.keep(r.path, e.id);
    if (!_valid(session) || _operation != operation) return;
    // Garder l’empreinte du document même après une correction dans UI-05.
    _history[e.id] = r.meta;
    expenses.add(e);
    await _persist();
    if (_valid(session)) notifyListeners();
  }

  Future<void> _publishBatch() {
    notifyListeners();
    return _persist();
  }

  void _discardAnalysis() {
    _operation = null;
    busy = false;
    pending = null;
    error = null;
    unawaited(_persist());
    notifyListeners();
  }
}

extension ReceiptFlow on PhotoExpenseProvider {
  PhotoFiles get accountPhotos => _photos;
  bool get scannerReady => _ready;
  ScanSource? get recoverySource => _restored;
  void consumeRecovery() {
    _restored = null;
  }

  Object get scanSession => _session;
  bool quickSave(ScanResult r) => _quick[r] == true;
  bool owns(ScanResult result) =>
      _valid(_session) && _operation != null && _owners[result] == _operation;
  Object? get activeOperation => busy ? _operation : null;
  Future<ScanResult?> review(
    ScanSource source,
    Future<bool> Function(String) preview, {
    Future<String?> Function()? obtain,
    ReceiptAnalysis? analyze,
  }) => _scan(source, preview: preview, obtain: obtain, analyze: analyze);
  void discardAnalysis() => _discardAnalysis();
}
