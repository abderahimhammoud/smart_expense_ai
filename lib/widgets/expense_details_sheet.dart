import 'dart:typed_data';

import '../language.dart';
import '../photo_expense/android_scan.dart';
import '../photo_expense/photo_provider.dart';

import 'package:flutter/material.dart';

import '../models/expense.dart';
import '../theme/app_theme.dart';
import '../theme/category_style.dart';
import '../utils/formatters.dart';

enum ExpenseAction { edit, delete }

class ExpenseDetailsSheet extends StatelessWidget {
  const ExpenseDetailsSheet({
    super.key,
    required this.expense,
    this.badge,
    this.photos,
    this.session,
  });
  final PhotoExpenseProvider? photos;
  final Object? session;
  final Expense expense;
  final Widget? badge;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final date = expense.date.toLocal();
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(kSpace24, kSpace8, kSpace24, kSpace24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  context.tr('Détails de la dépense'),
                  style: theme.textTheme.titleLarge,
                ),
              ),
              IconButton(
                tooltip: context.tr('Fermer'),
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          const SizedBox(height: kSpace16),
          Center(
            child: CircleAvatar(
              radius: kSpace32,
              backgroundColor: categoryBackgroundColor(expense.category),
              child: Icon(
                categoryIcon(expense.category),
                color: categoryForegroundColor,
                size: kSpace32,
              ),
            ),
          ),
          const SizedBox(height: kSpace12),
          Text(
            expense.description == expense.category
                ? context.tr(expense.category)
                : expense.description,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: kSpace8),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              formatMad(expense.amountMad),
              style: theme.textTheme.displaySmall,
            ),
          ),
          const Divider(height: kSpace32),
          for (final (label, value) in [
            (context.tr('Catégorie'), context.tr(expense.category)),
            (context.tr('Date'), formatDate(date)),
            if (date.hour != 0 || date.minute != 0)
              (
                context.tr('Heure'),
                TimeOfDay.fromDateTime(date).format(context),
              ),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: kSpace12),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: kSpace12,
                children: [
                  Text(
                    label,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  Text(value, style: theme.textTheme.titleMedium),
                ],
              ),
            ),
          if (badge != null)
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                badge!,
                if (photos?.meta(expense.id) != null &&
                    photos?.accountPhotos is LocalPhotos)
                  _Receipt(photos: photos!, session: session!, id: expense.id),
              ],
            ),
          const SizedBox(height: kSpace12),
          FilledButton.icon(
            onPressed: () => Navigator.pop(context, ExpenseAction.edit),
            icon: const Icon(Icons.edit_outlined),
            label: Text(context.tr('Modifier')),
          ),
          TextButton.icon(
            onPressed: () => Navigator.pop(context, ExpenseAction.delete),
            style: TextButton.styleFrom(
              foregroundColor: theme.colorScheme.error,
            ),
            icon: const Icon(Icons.delete_outline),
            label: Text(context.tr('Supprimer')),
          ),
        ],
      ),
    );
  }
}

class _Receipt extends StatefulWidget {
  const _Receipt({
    required this.photos,
    required this.session,
    required this.id,
  });
  final PhotoExpenseProvider photos;
  final Object session;
  final String id;

  @override
  State<_Receipt> createState() => _ReceiptState();
}

class _ReceiptState extends State<_Receipt> {
  late final data = (widget.photos.accountPhotos as LocalPhotos).thumbnail(
    widget.id,
  );
  bool get available =>
      widget.session == widget.photos.scanSession &&
      widget.photos.meta(widget.id) != null;

  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List?>(
    future: data,
    builder: (context, snapshot) {
      final bytes = snapshot.data;
      if (bytes == null || !available) return const SizedBox.shrink();
      return TextButton.icon(
        icon: const Icon(Icons.receipt_long_outlined),
        label: Text(context.tr('Voir le ticket')),
        onPressed: () {
          if (!available) return;
          showDialog<void>(
            context: context,
            builder: (context) => Dialog.fullscreen(
              child: Scaffold(
                appBar: AppBar(
                  leading: const CloseButton(),
                  title: Text(context.tr('Aperçu du ticket')),
                ),
                body: ListenableBuilder(
                  listenable: widget.photos,
                  builder: (context, _) => !available
                      ? const SizedBox.shrink()
                      : InteractiveViewer(
                          maxScale: 6,
                          child: Center(
                            child: Image.memory(
                              bytes,
                              semanticLabel: context.tr('Aperçu du ticket'),
                              errorBuilder: (_, _, _) =>
                                  const Icon(Icons.broken_image_outlined),
                            ),
                          ),
                        ),
                ),
              ),
            ),
          );
        },
      );
    },
  );
}
