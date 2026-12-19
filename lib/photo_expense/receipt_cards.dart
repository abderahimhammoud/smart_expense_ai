part of 'photo_screen.dart';

class _Intro extends StatelessWidget {
  const _Intro();
  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(kSpace20),
      margin: const EdgeInsets.only(bottom: kSpace20),
      decoration: const BoxDecoration(
        color: AppColors.ai,
        borderRadius: AppRadii.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const CircleAvatar(
            radius: 26,
            backgroundColor: AppColors.ink,
            foregroundColor: AppColors.ai,
            child: Icon(Icons.document_scanner_outlined, size: 28),
          ),
          const SizedBox(height: kSpace20),
          Text(
            context.tr('Du ticket à la dépense'),
            style: text.headlineSmall?.copyWith(color: AppColors.ink),
          ),
          const SizedBox(height: kSpace8),
          Text(
            context.tr(
              'Photographiez un reçu, une étiquette ou un paiement. Vérifiez les informations avant l’ajout.',
            ),
            style: text.bodyLarge?.copyWith(color: AppColors.ink),
          ),
        ],
      ),
    );
  }
}

class _Tips extends StatelessWidget {
  const _Tips({required this.smart});
  final bool smart;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(kSpace16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.tr('Pour une lecture précise'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          for (final (icon, label) in [
            (
              Icons.wb_sunny_outlined,
              context.tr('Posez le ticket à plat, en pleine lumière.'),
            ),
            (
              Icons.center_focus_strong,
              context.tr('Cadrez le total et vérifiez la netteté.'),
            ),
            if (!smart)
              (
                Icons.lock_outline,
                context.tr('La lecture reste sur cet appareil.'),
              ),
          ])
            Padding(
              padding: const EdgeInsets.only(top: kSpace12),
              child: Row(
                children: [
                  Icon(icon, size: 20),
                  const SizedBox(width: kSpace12),
                  Expanded(child: Text(label)),
                ],
              ),
            ),
        ],
      ),
    ),
  );
}

class _Preview extends StatelessWidget {
  const _Preview(this.bytes, {required this.zoom, required this.onZoom});
  final Uint8List bytes;
  final bool zoom;
  final VoidCallback onZoom;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: AppRadii.card,
    child: ColoredBox(
      color: AppColors.darkBackground,
      child: Stack(
        children: [
          AnimatedContainer(
            curve: AppMotion.change,
            duration: AppMotion.duration(context),
            height: MediaQuery.sizeOf(context).height * (zoom ? 0.74 : 0.36),
            width: double.infinity,
            child: InteractiveViewer(
              maxScale: 5,
              child: Image.memory(
                bytes,
                fit: BoxFit.contain,
                semanticLabel: context.tr('Aperçu du ticket'),
                errorBuilder: (_, _, _) => Center(
                  child: Text(
                    context.tr('Aperçu indisponible'),
                    style: TextStyle(color: AppColors.surface),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 8,
            right: 8,
            child: IconButton.filled(
              tooltip: context.tr(zoom ? 'Réduire' : 'Agrandir'),
              onPressed: onZoom,
              icon: Icon(zoom ? Icons.fullscreen_exit : Icons.fullscreen),
            ),
          ),
        ],
      ),
    ),
  );
}

class _ResultCard extends StatelessWidget {
  const _ResultCard(this.result, this.correctedDate, this.onChangeDate);
  final ScanResult result;
  final DateTime? correctedDate;
  final VoidCallback onChangeDate;
  @override
  Widget build(BuildContext context) {
    final e = result.expense;
    final r = result.extraction;
    final theme = Theme.of(context);
    return Semantics(
      liveRegion: true,
      child: Reveal(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(kSpace20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  context.tr('Résultat de la lecture'),
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: kSpace12),
                Text(
                  r.ambiguous
                      ? context.tr('Montant à préciser')
                      : r.amount == null
                      ? context.tr('Total non détecté')
                      : r.currency == '?'
                      ? context.tr('Devise à préciser')
                      : r.currency == 'MAD'
                      ? formatMad(r.amount!)
                      : '${r.amount} ${r.currency}',
                  style: theme.textTheme.headlineSmall,
                ),
                if (r.ambiguous)
                  Text(
                    r.candidates
                        .map((c) => '${c.amount} ${r.currency}')
                        .toSet()
                        .join(' · '),
                  ),
                if (r.currency != 'MAD' && e.amountMad > 0)
                  Text(
                    fillMessage(context.tr('Conversion indicative · {0}'), [
                      formatMad(e.amountMad),
                    ]),
                  ),
                const Divider(height: kSpace32),
                Text(
                  r.merchant ??
                      r.description ??
                      context.tr('Commerçant non détecté'),
                  style: theme.textTheme.titleMedium,
                ),
                if (!r.dateDetected && correctedDate == null)
                  Text(context.tr('Date non détectée')),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: OutlinedButton.icon(
                    onPressed: onChangeDate,
                    icon: const Icon(Icons.edit_calendar_outlined),
                    label: Text(formatDate(correctedDate ?? e.date)),
                  ),
                ),
                const SizedBox(height: kSpace12),
                Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: categoryBackgroundColor(e.category),
                      foregroundColor: categoryForegroundColor,
                      child: Icon(categoryIcon(e.category)),
                    ),
                    const SizedBox(width: kSpace12),
                    Expanded(
                      child: Text(
                        fillMessage(context.tr('Catégorie suggérée · {0}'), [
                          context.tr(e.category),
                        ]),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _History extends StatelessWidget {
  const _History(this.session);
  final Object session;
  @override
  Widget build(BuildContext context) {
    final p = context.watch<PhotoExpenseProvider>();
    final all = context.watch<ExpenseProvider>().all;
    final photos = p.accountPhotos;
    final entries =
        [
          for (final e in all)
            if (p.meta(e.id) != null) e,
        ]..sort(
          (a, b) => p.meta(b.id)!.createdAt.compareTo(p.meta(a.id)!.createdAt),
        );
    return Scaffold(
      appBar: brandBar(context, context.tr('Historique des scans')),
      body: ListView(
        padding: pageInsets(context),
        children: [
          if (p.scanSession != session)
            Text(context.tr('Session terminée'))
          else if (entries.isEmpty)
            Text(context.tr('Aucun scan enregistré'))
          else ...[
            for (final e in entries)
              Card(
                child: ListTile(
                  leading: photos is LocalPhotos
                      ? FutureBuilder<Uint8List?>(
                          key: ValueKey(e.id),
                          future: photos.thumbnail(e.id),
                          builder: (_, snapshot) {
                            final bytes = snapshot.data;
                            if (bytes == null || session != p.scanSession) {
                              return const Icon(Icons.receipt_long_outlined);
                            }
                            return ClipRRect(
                              borderRadius: AppRadii.small,
                              child: Image.memory(
                                bytes,
                                cacheWidth: 120,
                                width: 42,
                                height: 52,
                                fit: BoxFit.cover,
                                semanticLabel: context.tr(
                                  'Miniature du ticket',
                                ),
                                errorBuilder: (_, _, _) =>
                                    const Icon(Icons.receipt_long_outlined),
                              ),
                            );
                          },
                        )
                      : null,
                  title: Text(e.description),
                  subtitle: Text(
                    '${formatDate(e.date)} · ${formatMad(e.amountMad)}\n${p.meta(e.id)!.status == ScanStatus.confirmed ? context.tr("Confirmé") : context.tr("À vérifier")}',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () =>
                      Navigator.pushNamed(context, Routes.form, arguments: e),
                ),
              ),
            ConfirmAction(
              label: context.tr('Effacer les données de scan'),
              question: context.tr(
                'Supprimer les photos et les données de scan ?',
              ),
              detail: context.tr('Les dépenses seront conservées.'),
              action: context.tr('Effacer'),
              onConfirm: () {
                if (p.scanSession == session) return p.clear();
              },
            ),
          ],
        ],
      ),
    );
  }
}
