part of 'photo_provider.dart';

class SmartBatch {
  SmartBatch(this.entries, this.duplicates, this.warnings);
  final List<Expense> entries;
  final Set<String> duplicates;
  final List<String> warnings;
}

extension SmartScan on PhotoExpenseProvider {
  ScanResult _smartResult(
    Map<String, dynamic> data,
    ScanSource source,
    String path,
  ) {
    final rows = data['items'] as List;
    if (rows.isEmpty) throw ScanFailure.noItems;
    if (rows.length > 100) throw const FormatException();
    final currency = data['currency'] as String;
    final rate = currency == 'MAD' ? 1.0 : rates[currency];
    if (rate == null) throw ScanFailure.unsupported;
    final entries = <Expense>[];
    final duplicates = <String>{};
    final warnings = <String>{};
    final now = clock();
    final today = DateTime(now.year, now.month, now.day);
    final prefix = 'scan-${DateTime.now().microsecondsSinceEpoch}';
    var sum = 0;
    for (final row in rows) {
      final name = (row['description'] as String).trim();
      final cents = row['cents'] as int;
      final amount = (cents * rate).round() / 100;
      if (name.isEmpty ||
          name.length > 100 ||
          cents <= 0 ||
          cents > 999999999 ||
          amount <= 0) {
        throw const FormatException();
      }
      sum += cents;
      var date = DateTime.tryParse(row['date'] ?? '');
      if (date == null || date.isAfter(today) || _day(date) != row['date']) {
        warnings.add('Date absente ou invalide. La date du jour est proposée.');
        date = today;
      }
      final category = classify(name, rules.rules).category;
      final entry = Expense(
        id: '$prefix-${entries.length}',
        description: name,
        amountMad: amount,
        date: date,
        category: category == 'Autres' ? row['category'] as String : category,
      );
      final key = scanKey(entry);
      if (_history.values.any((m) => m.key == key) ||
          [...expenses.all, ...entries].any(
            (e) =>
                _day(e.date) == _day(entry.date) &&
                (e.amountMad - amount).abs() <= .010001 &&
                similar(e.description, name),
          )) {
        duplicates.add(entry.id);
      }
      entries.add(entry);
    }
    final total = data['totalCents'] as int?;
    if (total != null && total != sum) {
      warnings.add(
        'Total imprimé : ${(total / 100).toStringAsFixed(2)} $currency. Les lignes totalisent ${(sum / 100).toStringAsFixed(2)} $currency. Vérifiez les montants.',
      );
    }
    if (currency != 'MAD') {
      warnings.add('Taux indicatif : 1 $currency ≈ $rate MAD');
    }
    final first = entries.first;
    return ScanResult(
      first,
      ScanMeta(
        first.id,
        ScanStatus.needsReview,
        0,
        DocumentType.receipt,
        source,
        now,
        scanKey(first),
      ),
      ExtractionResult(
        DocumentType.receipt,
        sum / 100,
        currency,
        null,
        null,
        first.date,
        0,
        warnings.toList(),
        const [],
        entries.map((e) => e.description).toList(),
      ),
      '',
      duplicates.isNotEmpty,
      path,
      batch: SmartBatch(entries, duplicates, warnings.toList()),
    );
  }

  Future<void> saveSelected(ScanResult result, Set<String> selection) async {
    if (!owns(result)) throw StateError('Session terminée');
    final entries = result.batch!.entries
        .where((e) => selection.contains(e.id))
        .toList();
    if (entries.isEmpty) throw StateError('Sélection vide');
    final session = _session;
    final photos = _photos;
    // Store a single copy of the shared receipt with the first selected entry.
    if (keepPhoto) await photos.keep(result.path, entries.first.id);
    if (!owns(result)) throw StateError('Session terminée');
    await expenses.addBatch(entries);
    _owners[result] = null;
    try {
      if (!_valid(session)) return;
      for (final e in entries) {
        _history[e.id] = ScanMeta(
          e.id,
          ScanStatus.confirmed,
          0,
          DocumentType.receipt,
          result.meta.source,
          result.meta.createdAt,
          scanKey(e),
        );
      }
      await _publishBatch();
    } finally {
      await files.release(result.path);
    }
  }
}
