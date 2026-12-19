import '../language.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:smart_expense_ai/widgets/brand.dart';

import 'capture_provider.dart';
import 'models.dart';

class LearnModeScreen extends StatefulWidget {
  const LearnModeScreen({super.key});
  @override
  State<LearnModeScreen> createState() => _LearnModeScreenState();
}

class _LearnModeScreenState extends State<LearnModeScreen>
    with WidgetsBindingObserver {
  late final p = context.read<CaptureProvider>();
  Timer? timer, expiry;
  List<RawNotification> entries = [];
  bool running = false, busy = false;
  String? error;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && running) {
      stop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    stop(refresh: false);
    super.dispose();
  }

  void stop({bool refresh = true}) {
    timer?.cancel();
    expiry?.cancel();
    entries = [];
    if (running) {
      unawaited(p.service.stopLearnMode().catchError((Object _) {}));
    }
    running = false;
    if (refresh && mounted) setState(() {});
  }

  Future<void> start() async {
    setState(() {
      running = true;
      error = null;
    });
    try {
      await p.service.startLearnMode(5);
      if (!mounted || !running) return;
      expiry = Timer(const Duration(minutes: 5), stop);
      timer = Timer.periodic(const Duration(seconds: 2), (_) async {
        if (busy) return;
        busy = true;
        try {
          if (!await p.service.isAccessGranted()) {
            stop();
            return;
          }
          final rows = await p.service.getLearnBuffer();
          if (mounted && running) {
            setState(() => entries = rows.reversed.toList());
          }
        } catch (_) {
          stop();
        } finally {
          busy = false;
        }
      });
    } catch (_) {
      error = 'Service indisponible.';
      stop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final allowed = context.watch<CaptureProvider>().allowlist;
    return Scaffold(
      appBar: brandBar(context, context.tr('Mode apprentissage (5 min)')),
      body: ListView(
        padding: pageInsets(context),
        children: [
          Text(
            context.tr(
              'Uniquement sur votre propre téléphone. Ne partagez jamais de captures d’écran.',
            ),
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(color: Theme.of(context).colorScheme.error),
          ),
          const SizedBox(height: 12),
          Text(
            context.tr(
              'Pendant cinq minutes, les notifications de toutes les applications peuvent apparaître ici. Le tampon temporaire est effacé à l’arrêt ou en quittant cet écran.',
            ),
          ),
          if (error != null) Text(context.tr(error!)),
          FilledButton(
            onPressed: running ? stop : start,
            child: Text(
              context.tr(
                running ? 'Arrêter et effacer' : 'Démarrer pendant 5 min',
              ),
            ),
          ),
          for (final row in entries)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      row.package,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(row.title),
                    Text(row.text),
                    if (!allowed.contains(row.package))
                      TextButton(
                        onPressed: () => p.configure(package: row.package),
                        child: Text(
                          context.tr('Ajouter ce package à la liste'),
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
