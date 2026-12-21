import '../language.dart';
import '../services/cloud_session.dart';

import 'dart:async';

import '../providers/expense_provider.dart';
import '../theme/app_theme.dart';
import '../theme/category_style.dart';
import '../widgets/settings_action.dart';
import '../widgets/expense_date_picker.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:smart_expense_ai/models/expense.dart';
import 'package:smart_expense_ai/models/expense_draft.dart';
import 'package:smart_expense_ai/photo_expense/android_scan.dart';
import 'package:smart_expense_ai/photo_expense/photo_provider.dart';
import 'package:smart_expense_ai/routes.dart';
import 'package:smart_expense_ai/utils/formatters.dart';
import 'package:smart_expense_ai/widgets/brand.dart';
part 'receipt_cards.dart';

class PhotoDraft extends ExpenseDraft {
  PhotoDraft(this.result, {DateTime? date})
    : super(result.expense.copyWith(date: date));
  final ScanResult result;
}

class ScanButton extends StatelessWidget {
  const ScanButton({super.key});
  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: context.tr('Scanner'),
    color: Theme.of(context).colorScheme.onSurface,
    icon: const Icon(Icons.document_scanner_outlined),
    onPressed: () => openScanner(context),
  );
}

void openScanner(BuildContext context, {ScanSource? recovery}) {
  Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => PhotoExpenseScreen(recovery: recovery),
    ),
  );
}

class PhotoExpenseScreen extends StatefulWidget {
  const PhotoExpenseScreen({super.key, this.recovery});
  final ScanSource? recovery;
  @override
  State<PhotoExpenseScreen> createState() => _PhotoState();
}

class _PhotoState extends State<PhotoExpenseScreen> {
  late final scanner = context.read<PhotoExpenseProvider?>();
  late final Object? session;
  final scroll = ScrollController();
  Completer<bool>? decision;
  Uint8List? image;
  ScanResult? result;
  DateTime? correctedDate;
  Expense? added;
  String? error;
  bool saving = false, zoom = false;
  bool smart = false;
  final selected = <String>{};
  int request = 0;
  Object? operation;
  bool get active => mounted && scanner?.scanSession == session;
  @override
  void initState() {
    super.initState();
    final p = scanner;
    session = p?.scanSession;
    if (p != null) {
      p.addListener(sessionChanged);
      if (widget.recovery != null) {
        error = 'Impossible de reprendre cette importation. Veuillez sélectionner à nouveau votre ticket.';
      }
    }
  }

  void sessionChanged() {
    if (!active && mounted) {
      request++;
      decline();
      final r = result;
      if (r != null && !saving) unawaited(scanner!.finish(r, null));
      image = null;
      result = null;
      added = null;
    }
  }

  void decline() {
    final c = decision;
    if (c != null && !c.isCompleted) c.complete(false);
    decision = null;
  }

  @override
  void dispose() {
    scanner?.removeListener(sessionChanged);
    final p = scanner;
    if (p != null && operation != null && p.activeOperation == operation) {
      // Ne pas notifier pendant le démontage, ni annuler un nouveau choix.
      scheduleMicrotask(() {
        if (p.activeOperation == operation) p.discardAnalysis();
      });
    }
    decline();
    final r = result;
    if (r != null && !saving) unawaited(scanner!.finish(r, null));
    scroll.dispose();
    super.dispose();
  }

  void top() {
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  void reset() {
    final p = scanner!;
    request++;
    decline();
    if (operation != null && p.activeOperation == operation) {
      p.discardAnalysis();
    }
    final r = result;
    if (r != null) unawaited(p.finish(r, null));
    setState(() {
      image = null;
      result = null;
      added = null;
      error = null;
      zoom = false;
    });
    top();
  }

  Future<void> run(
    ScanSource source, {
    Future<String?> Function()? obtain,
  }) async {
    final p = scanner!;
    if (!active || p.busy || saving) return;
    reset();
    final token = request;
    bool valid() => active && token == request;
    try {
      final cloud = context.read<CloudSession?>();
      final bearer = cloud?.token;
      smart = smart && bearer != null;
      final review = p.review(
        source,
        (path) async {
          if (!valid()) return false;
          final bytes = await readReceipt(p.picker, path);
          if (!valid()) return false;
          final c = Completer<bool>();
          setState(() {
            image = bytes;
            decision = c;
          });
          top();
          return c.future;
        },
        obtain: obtain,
        analyze: !smart || bearer == null
            ? null
            : () async {
                final bytes = await compute(receiptJpeg, image!);
                if (!valid() || cloud?.token != bearer) {
                  throw ScanFailure.online;
                }
                return cloud!.analyzeReceipt(bytes);
              },
      );
      operation = p.activeOperation;
      final r = await review;
      if (!valid()) {
        if (r != null) await p.finish(r, null);
        return;
      }
      setState(() {
        result = r;
        correctedDate = null;
        selected.clear();
        final batch = r?.batch;
        if (batch != null) {
          selected.addAll(
            batch.entries
                .map((e) => e.id)
                .where((id) => !batch.duplicates.contains(id)),
          );
        }
        if (r == null) image = null;
      });
      top();
    } catch (_) {
      if (valid()) {
        setState(() {
          image = null;
          error = 'Lecture impossible. Choisissez une autre image.';
        });
      }
    }
  }

  Future<void> changeDate(ScanResult r, Expense entry) async {
    final date = await pickExpenseDate(context, correctedDate ?? entry.date);
    if (date == null || !active || result != r || !scanner!.owns(r)) return;
    setState(() {
      if (r.batch == null) {
        correctedDate = date;
      } else {
        scanner!.changeBatchDate(r, entry, date);
      }
    });
  }

  Future<void> submit({required bool edit}) async {
    final r = result;
    final p = scanner!;
    if (!active || r == null || saving || !p.owns(r)) return;
    setState(() => saving = true);
    try {
      final expense = edit
          ? await Navigator.pushNamed<Expense>(
              context,
              Routes.form,
              arguments: PhotoDraft(r, date: correctedDate),
            )
          : r.expense.copyWith(date: correctedDate);
      if (!active || expense == null) {
        if (!active) await p.finish(r, null);
        return;
      }
      await p.finish(r, expense);
      if (!active) return;
      if (!p.expenses.all.contains(expense)) {
        throw StateError('Ajout non observable');
      }
      setState(() {
        added = expense;
        result = null;
        image = null;
      });
      top();
    } catch (_) {
      if (active) {
        setState(() {
          error = 'Enregistrement incomplet. Vérifiez vos dépenses avant de réessayer.';
          result = null;
          image = null;
        });
      }
    } finally {
      if (active) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<PhotoExpenseProvider?>();
    final available = p != null && p.enabled && !kIsWeb;
    final cloud = context.watch<CloudSession?>();
    final premium = cloud != null && cloud.signedIn && cloud.premium;
    final current = added;
    final r = result;
    final busy = p?.busy ?? false;
    final preview = decision != null;
    final message =
        error ??
        switch (p?.error) {
          ScanFailure.denied => 'Accès refusé. Vérifiez les autorisations dans les paramètres Android.',
          ScanFailure.unavailable => 'Appareil photo ou galerie indisponible.',
          ScanFailure.empty => 'Aucun texte détecté. Améliorez l’éclairage ou rapprochez le ticket.',
          ScanFailure.online =>
            'Analyse IA indisponible. Réessayez ou utilisez la lecture locale.',
          ScanFailure.noItems =>
            'Aucune dépense lisible. Essayez une autre photo.',
          ScanFailure.unsupported => 'Devise inconnue ou non prise en charge. Vérifiez le ticket manuellement.',
          ScanFailure.failed =>
            'Image illisible ou analyse impossible. Essayez une autre image.',
          null => null,
        };
    return Scaffold(
      appBar: brandBar(
        context,
        context.tr('Scanner un ticket'),
        actions: [
          if (available && active && p.scannerReady && !busy && !saving)
            IconButton(
              tooltip: context.tr('Historique des scans'),
              icon: const Icon(Icons.history_rounded),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => _History(session!)),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          controller: scroll,
          padding: pageInsets(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!active)
                Text(context.tr('Session terminée'))
              else if (!available) ...[
                const _Intro(),
                Text(
                  context.tr(
                    'Le scanner de tickets est disponible sur Android. Vous pouvez saisir votre dépense manuellement.',
                  ),
                ),
                _manual(context),
              ] else if (!p.scannerReady) ...[
                Text(
                  context.tr(
                    'Scanner indisponible. Vérifiez le chargement du compte.',
                  ),
                ),
                _manual(context),
              ] else if (current != null) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(kSpace20),
                    child: Semantics(
                      liveRegion: true,
                      child: Column(
                        children: [
                          const Icon(
                            Icons.check_circle_outline_rounded,
                            size: 44,
                          ),
                          Text(
                            context.tr('Dépense ajoutée'),
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          Text(current.description),
                          Text(formatDate(current.date)),
                          Text(
                            formatMad(current.amountMad),
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                FilledButton(
                  onPressed: reset,
                  child: Text(context.tr('Scanner un autre ticket')),
                ),
                Wrap(
                  alignment: WrapAlignment.center,
                  children: [
                    TextButton(
                      onPressed: () {
                        if (active) {
                          p.undo(current.id);
                          reset();
                        }
                      },
                      child: Text(context.tr('Annuler')),
                    ),
                    TextButton(
                      onPressed: () {
                        if (active) {
                          reset();
                          Navigator.pushNamed(
                            context,
                            Routes.form,
                            arguments: current,
                          );
                        }
                      },
                      child: Text(context.tr('Modifier')),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(context.tr('Terminer')),
                    ),
                  ],
                ),
              ] else ...[
                if (!busy && r == null && message == null && image == null)
                  const _Intro(),
                if (premium &&
                    !busy &&
                    r == null &&
                    available &&
                    p.scannerReady)
                  SwitchListTile(
                    secondary: const Icon(Icons.auto_awesome),
                    title: Text(context.tr('Scanner IA · Premium')),
                    subtitle: Text(
                      context.tr(
                        smart
                            ? 'Lecture en ligne · Une dépense par article. La photo sera envoyée au serveur et à OpenAI lors de l’analyse.'
                            : 'Lecture sur cet appareil · Une dépense pour le total.',
                      ),
                    ),
                    value: smart,
                    onChanged: (v) => setState(() => smart = v),
                  ),
                if (message != null)
                  Semantics(
                    liveRegion: true,
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(kSpace16),
                        child: Text(
                          context.tr(message),
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    ),
                  ),
                if (p.error == ScanFailure.denied)
                  TextButton(
                    onPressed: settings,
                    child: Text(context.tr('Ouvrir les paramètres')),
                  ),
                if (image != null && r == null) ...[
                  _Preview(
                    image!,
                    zoom: zoom,
                    onZoom: () => setState(() => zoom = !zoom),
                  ),
                  const SizedBox(height: kSpace12),
                ],
                if (preview) ...[
                  if (smart)
                    Text(
                      context.tr(
                        'En lançant l’analyse IA, vous envoyez la photo à notre serveur et à OpenAI. Masquez les données sensibles avant l’envoi.',
                      ),
                    ),
                  FilledButton.icon(
                    onPressed: () {
                      final c = decision;
                      if (c == null) return;
                      setState(() => decision = null);
                      c.complete(true);
                      top();
                    },
                    icon: const Icon(Icons.auto_awesome),
                    label: Text(
                      smart
                          ? context.tr('Envoyer et analyser avec l’IA')
                          : context.tr('Analyser le ticket'),
                    ),
                  ),
                  Wrap(
                    alignment: WrapAlignment.center,
                    children: [
                      TextButton(
                        onPressed: () {
                          reset();
                          run(ScanSource.camera);
                        },
                        child: Text(context.tr('Reprendre la photo')),
                      ),
                      TextButton(
                        onPressed: () {
                          reset();
                          run(ScanSource.gallery);
                        },
                        child: Text(context.tr('Changer d’image')),
                      ),
                      TextButton(
                        onPressed: reset,
                        child: Text(context.tr('Annuler')),
                      ),
                    ],
                  ),
                ] else if (busy || saving) ...[
                  if (busy && !AppMotion.reduced(context))
                    const LinearProgressIndicator(),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      saving
                          ? context.tr('Validation en cours…')
                          : image == null
                          ? context.tr('Préparation de l’image…')
                          : context.tr('Analyse du ticket…'),
                    ),
                  ),
                  if (!saving && image != null)
                    TextButton(
                      onPressed: reset,
                      child: Text(context.tr('Ignorer cette analyse')),
                    ),
                ] else if (r != null) ...[
                  if (r.batch != null) ...[
                    _batchReview(r),
                    if (image != null)
                      _Preview(
                        image!,
                        zoom: zoom,
                        onZoom: () => setState(() => zoom = !zoom),
                      ),
                  ] else ...[
                    _ResultCard(
                      r,
                      correctedDate,
                      () => changeDate(r, r.expense),
                    ),
                    const SizedBox(height: kSpace12),
                    if (p.quickSave(r))
                      FilledButton(
                        onPressed: () => submit(edit: false),
                        child: Text(context.tr('Confirmer l’ajout')),
                      ),
                    FilledButton.tonal(
                      onPressed: () => submit(edit: true),
                      child: Text(context.tr('Vérifier la dépense')),
                    ),
                    TextButton(
                      onPressed: reset,
                      child: Text(context.tr('Changer de ticket')),
                    ),
                    ScanDetails(r),
                    if (image != null)
                      _Preview(
                        image!,
                        zoom: zoom,
                        onZoom: () => setState(() => zoom = !zoom),
                      ),
                  ],
                ] else ...[
                  FilledButton.icon(
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: Text(context.tr('Prendre une photo')),
                    onPressed: () => run(ScanSource.camera),
                  ),
                  const SizedBox(height: kSpace12),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.photo_library_outlined),
                    label: Text(context.tr('Importer une image')),
                    onPressed: () => run(ScanSource.gallery),
                  ),
                  _manual(context),
                  _Tips(smart: premium && smart),
                  if (kDebugMode)
                    ExpansionTile(
                      expansionAnimationStyle: AppMotion.overlay(context),
                      title: Text(context.tr('Utiliser un reçu de démo')),
                      children: [
                        for (final name in [
                          'marche',
                          'restaurant',
                          'incline',
                          'casque',
                        ])
                          ListTile(
                            title: Text(name),
                            onTap: () => run(
                              ScanSource.gallery,
                              obtain: () => demoPath(name),
                            ),
                          ),
                      ],
                    ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _batchReview(ScanResult r) {
    final batch = r.batch!;
    final sum = batch.entries
        .where((e) => selected.contains(e.id))
        .fold<double>(0, (a, e) => a + e.amountMad);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          context.tr('Vérifiez les dépenses'),
          style: Theme.of(context).textTheme.titleLarge,
        ),
        for (final warning in batch.warnings)
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: Text(fillMessage(context.tr(warning.key), warning.args)),
          ),
        for (final e in batch.entries)
          CheckboxListTile(
            value: selected.contains(e.id),
            secondary: IconButton(
              tooltip: context.tr('Choisir la date'),
              icon: const Icon(Icons.edit_calendar_outlined),
              onPressed: () => changeDate(r, e),
            ),
            title: Text(e.description),
            subtitle: Text(
              '${context.tr(e.category)} · ${formatDate(e.date)}\n${formatMad(e.amountMad)}${batch.duplicates.contains(e.id) ? " · ${context.tr("Doublon probable")}" : ""}',
            ),
            onChanged: (v) => setState(() {
              if (v == true) {
                selected.add(e.id);
              } else {
                selected.remove(e.id);
              }
            }),
          ),
        FilledButton(
          onPressed: selected.isEmpty ? null : () => saveBatch(r),
          child: Text(
            fillMessage(context.tr('Enregistrer ({0}) · {1}'), [
              selected.length,
              formatMad(sum),
            ]),
          ),
        ),
        TextButton(
          onPressed: reset,
          child: Text(context.tr('Changer de ticket')),
        ),
      ],
    );
  }

  Future<void> saveBatch(ScanResult r) async {
    final p = scanner!;
    if (saving || !active || !p.owns(r)) return;
    setState(() => saving = true);
    try {
      await p.saveSelected(r, selected);
      if (!mounted || !active) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            fillMessage(context.tr('Dépenses enregistrées : {0}'), [
              selected.length,
            ]),
          ),
        ),
      );
      reset();
    } catch (_) {
      if (active) {
        final saved = !p.owns(r);
        if (saved) reset();
        setState(
          () => error = saved
              ? 'Dépenses enregistrées, historique de scan incomplet.'
              : 'Ajout impossible. Réessayez.',
        );
      }
    } finally {
      if (active) setState(() => saving = false);
    }
  }

  Widget _manual(BuildContext context) => TextButton(
    onPressed: () => Navigator.pushNamed(context, Routes.form),
    child: Text(context.tr('Ajouter une dépense manuellement')),
  );
  Future<void> settings() async {
    try {
      await const MethodChannel('finfloussi/photo_expense')
          .invokeMethod<void>('settings');
    } catch (_) {
      if (active) {
        setState(
          () => error =
              'Ouvrez les paramètres Android puis Applications et FinFloussi.',
        );
      }
    }
  }
}

class ScanDetails extends StatelessWidget {
  const ScanDetails(this.result, {super.key});
  final ScanResult result;
  @override
  Widget build(BuildContext context) {
    final r = result.extraction;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (result.duplicate)
          Card(
            color: Theme.of(context).colorScheme.errorContainer,
            child: ListTile(
              leading: Icon(Icons.copy),
              title: Text(context.tr('Doublon probable')),
            ),
          ),
        Text(context.tr('Lecture : modèle local ML Kit')),

        const SizedBox(height: 12),
        Text(
          fillMessage(context.tr('Indice de lecture : {0} %'), [
            (r.confidence * 100).round(),
          ]),
        ),
        LinearProgressIndicator(value: r.confidence),
        if (r.currency != 'MAD' && result.expense.amountMad > 0)
          Text(
            '${r.amount ?? "?"} ${r.currency} · ${context.tr('Taux indicatif')}',
          ),
        for (final note in r.notes)
          Text(
            note.startsWith('Autre prix : ')
                ? '${context.tr("Autre prix")} : ${note.substring(13)}'
                : context.tr(note),
          ),
        ExpansionTile(
          expansionAnimationStyle: AppMotion.overlay(context),
          title: Text(context.tr('Texte lu')),
          children: [SelectableText(result.text)],
        ),
        const SizedBox(height: 14),
      ],
    );
  }
}

class ScanBadge extends StatelessWidget {
  const ScanBadge(this.meta, {super.key});
  final ScanMeta meta;
  @override
  Widget build(BuildContext context) => Chip(
    visualDensity: VisualDensity.compact,
    backgroundColor: Theme.of(context).colorScheme.primaryContainer,
    label: Text(
      context.tr('Scan'),
      style: TextStyle(color: Theme.of(context).colorScheme.onPrimaryContainer),
    ),
    avatar: meta.status == ScanStatus.confirmed
        ? null
        : Tooltip(
            message: context.tr('À vérifier'),
            child: Icon(Icons.circle, size: 10, color: AppColors.warning),
          ),
  );
}

class PhotoSettings extends StatelessWidget {
  const PhotoSettings({super.key});
  Future<void> edit(
    BuildContext context,
    PhotoExpenseProvider p,
    String code,
  ) async {
    final session = p.scanSession;
    final form = GlobalKey<FormState>();
    double? rate;
    await showDialog<void>(
      context: context,
      animationStyle: AppMotion.overlay(context),
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(
          fillMessage(context.tr('Taux indicatif · 1 {0} en MAD'), [code]),
        ),
        content: Form(
          key: form,
          child: TextFormField(
            initialValue: p.rates[code].toString(),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            validator: (s) {
              rate = double.tryParse((s ?? '').replaceAll(',', '.'));
              return rate != null && rate!.isFinite && rate! > 0
                  ? null
                  : context.tr('Taux invalide');
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(context.tr('Annuler')),
          ),
          FilledButton(
            onPressed: () {
              if (p.scanSession == session && form.currentState!.validate()) {
                p.configure(currency: code, rate: rate);
                Navigator.pop(ctx);
              }
            },
            child: Text(context.tr('Enregistrer')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<PhotoExpenseProvider>();
    if (!p.scannerReady) return const SizedBox.shrink();
    return Card(
      child: ExpansionTile(
        expansionAnimationStyle: AppMotion.overlay(context),
        leading: const Icon(Icons.document_scanner_outlined),
        title: Text(context.tr('Photo en dépense')),
        subtitle: Text(context.tr('Scanner et gérer les reçus')),
        children: [
          ListTile(
            title: Text(context.tr('Scanner')),
            onTap: () => openScanner(context),
          ),
          SwitchListTile(
            title: Text(
              context.tr('Proposer l’ajout rapide après vérification'),
            ),
            value: p.autoSave,
            onChanged: (v) => p.configure(auto: v),
          ),
          SwitchListTile(
            title: Text(context.tr('Conserver la photo')),
            subtitle: Text(context.tr('Copie locale pendant 60 jours maximum')),
            value: p.keepPhoto,
            onChanged: (v) => p.configure(keep: v),
          ),
          for (final rate in p.rates.entries)
            ListTile(
              title: Text('1 ${rate.key} ≈ ${rate.value} MAD'),
              subtitle: Text(context.tr('Taux indicatif')),
              trailing: const Icon(Icons.edit_outlined),
              onTap: () => edit(context, p, rate.key),
            ),
          ConfirmAction(
            label: context.tr('Effacer les données de scan'),
            question: context.tr(
              'Supprimer les photos et les données de scan ?',
            ),
            detail: context.tr('Les dépenses seront conservées.'),
            action: context.tr('Effacer'),
            onConfirm: p.clear,
          ),
        ],
      ),
    );
  }
}
