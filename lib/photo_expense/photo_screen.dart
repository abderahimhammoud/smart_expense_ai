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
import 'package:smart_expense_ai/wallet_capture/capture_inbox_screen.dart'
    show AiBadge;

class PhotoDraft extends ExpenseDraft {
  PhotoDraft(this.result) : super(result.expense);
  final ScanResult result;
}

class ScanButton extends StatelessWidget {
  const ScanButton({super.key});
  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Scanner',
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

void showAdded(BuildContext context, Expense e, PhotoExpenseProvider p) {
  final messenger = ScaffoldMessenger.of(context);
  final nav = Navigator.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      duration: const Duration(seconds: 10),
      persist: false,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Ajouté : ${e.description} — ${formatMad(e.amountMad)}'),
          Wrap(
            children: [
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: Theme.of(context).colorScheme.inversePrimary,
                ),
                onPressed: () {
                  messenger.hideCurrentSnackBar();
                  p.undo(e.id);
                },
                child: const Text('Annuler'),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: Theme.of(context).colorScheme.inversePrimary,
                ),
                onPressed: () {
                  messenger.hideCurrentSnackBar();
                  nav.pushNamed(Routes.form, arguments: e);
                },
                child: const Text('Modifier'),
              ),
            ],
          ),
        ],
      ),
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
  @override
  void initState() {
    super.initState();
    if (widget.recovery != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          run(
            widget.recovery!,
            obtain:
                (context.read<PhotoExpenseProvider>().picker as AndroidPicker)
                    .recover,
          );
        }
      });
    }
  }

  Future<void> run(
    ScanSource source, {
    Future<String?> Function()? obtain,
  }) async {
    final p = context.read<PhotoExpenseProvider>();
    if (p.busy) return;
    try {
      final r = await p.scan(source, obtain: obtain);
      if (!mounted) {
        if (r != null && r.meta.status == ScanStatus.needsReview) {
          await p.finish(r, null);
        }
        return;
      }
      if (r == null) {
        if (widget.recovery != null && p.error == null) Navigator.pop(context);
        return;
      }
      if (r.meta.status == ScanStatus.autoSaved) {
        showAdded(context, r.expense, p);
        Navigator.pop(context);
        return;
      }
      final edited = await Navigator.pushNamed<Expense>(
        context,
        Routes.form,
        arguments: PhotoDraft(r),
      );
      await p.finish(r, edited);
      if (mounted && edited != null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Dépense enregistrée')));
        Navigator.pop(context);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Impossible de terminer le scan. Vérifiez vos dépenses.',
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<PhotoExpenseProvider>();
    final message = switch (p.error) {
      ScanFailure.denied =>
        'Accès refusé. Autorisez l’accès dans les paramètres de l’application.',
      ScanFailure.unavailable => 'Appareil photo ou galerie indisponible.',
      ScanFailure.empty =>
        "Aucun texte détecté. Rapprochez-vous et améliorez l'éclairage.",
      ScanFailure.failed => 'Lecture impossible. Essayez une autre image.',
      null => null,
    };
    return PopScope(
      canPop: !p.busy,
      child: Scaffold(
        appBar: brandBar(context, 'Scanner une dépense'),
        body: ListView(
          padding: pageInsets(context),
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: BrandSurface(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 32,
                    horizontal: 20,
                  ),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: .12),
                        ),
                        child: const Icon(
                          Icons.document_scanner_outlined,
                          size: 54,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'Reçu, étiquette ou paiement',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleLarge
                            ?.copyWith(color: Colors.white),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Cadrez tout le document. La lecture reste sur cet appareil.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Color(0xFFE2EBFF), height: 1.5),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 32),
            if (p.busy) ...[
              const LinearProgressIndicator(),
              const Text('Lecture du document…'),
            ] else ...[
              SizedBox(
                height: 60,
                child: FilledButton.icon(
                  icon: const Icon(Icons.photo_camera_outlined),
                  onPressed: () => run(ScanSource.camera),
                  label: const Text('Prendre une photo'),
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                height: 60,
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.photo_library_outlined),
                  onPressed: () => run(ScanSource.gallery),
                  label: const Text('Choisir une image'),
                ),
              ),
              if (message != null)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    message,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              if (p.error == ScanFailure.denied)
                TextButton(
                  onPressed: () async {
                    try {
                      await const MethodChannel('finfloussi/photo_expense')
                          .invokeMethod<void>('settings');
                    } on PlatformException {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Ouvrez les paramètres Android puis Applications et FinFloussi.',
                            ),
                          ),
                        );
                      }
                    }
                  },
                  child: const Text('Ouvrir les paramètres'),
                ),
              if (kDebugMode)
                ExpansionTile(
                  title: const Text('Utiliser un reçu de démo'),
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
        ),
      ),
    );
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
            child: const ListTile(
              leading: Icon(Icons.copy),
              title: Text('Doublon probable'),
            ),
          ),
        const Text('Lecture : modèle local ML Kit'),
        const AiBadge.simulation(),
        const SizedBox(height: 12),
        Text('Confiance : ${(r.confidence * 100).round()} %'),
        LinearProgressIndicator(value: r.confidence),
        if (r.currency != 'MAD')
          Text('${r.amount ?? "?"} ${r.currency} · taux indicatif'),
        for (final note in r.notes) Text(note),
        ExpansionTile(
          title: const Text('Texte lu'),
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
    label: const Text('Scan'),
    avatar: meta.status == ScanStatus.confirmed
        ? null
        : const Tooltip(
            message: 'À vérifier',
            child: Icon(Icons.circle, size: 10, color: Colors.orange),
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
    final form = GlobalKey<FormState>();
    double? rate;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Taux indicatif · 1 $code en MAD'),
        content: Form(
          key: form,
          child: TextFormField(
            initialValue: p.rates[code].toString(),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            validator: (s) {
              rate = double.tryParse((s ?? '').replaceAll(',', '.'));
              return rate != null && rate!.isFinite && rate! > 0
                  ? null
                  : 'Taux invalide';
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) {
                p.configure(currency: code, rate: rate);
                Navigator.pop(ctx);
              }
            },
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<PhotoExpenseProvider>();
    return Card(
      child: ExpansionTile(
        leading: const Icon(Icons.document_scanner_outlined),
        title: const Text('Photo en dépense'),
        subtitle: const Text('Scanner et gérer les reçus'),
        children: [
          ListTile(
            title: const Text('Scanner'),
            onTap: () => openScanner(context),
          ),
          SwitchListTile(
            title: const Text(
              'Enregistrer automatiquement si la détection est sûre',
            ),
            value: p.autoSave,
            onChanged: (v) => p.configure(auto: v),
          ),
          SwitchListTile(
            title: const Text('Conserver la photo'),
            subtitle: const Text('Copie locale pendant 60 jours maximum'),
            value: p.keepPhoto,
            onChanged: (v) => p.configure(keep: v),
          ),
          for (final rate in p.rates.entries)
            ListTile(
              title: Text('1 ${rate.key} ≈ ${rate.value} MAD'),
              subtitle: const Text('Taux indicatif'),
              trailing: const Icon(Icons.edit_outlined),
              onTap: () => edit(context, p, rate.key),
            ),
          ListTile(
            title: const Text('Effacer les données de scan'),
            onTap: () async {
              final yes = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text(
                    'Supprimer les photos et les données de scan ?',
                  ),
                  content: const Text('Les dépenses seront conservées.'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Annuler'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Effacer'),
                    ),
                  ],
                ),
              );
              if (yes == true) await p.clear();
            },
          ),
        ],
      ),
    );
  }
}
