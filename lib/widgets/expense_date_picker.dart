import 'package:flutter/material.dart';

import '../language.dart';

Future<DateTime?> pickExpenseDate(BuildContext context, DateTime date) {
  final today = DateUtils.dateOnly(DateTime.now());
  final first = DateTime(2020);
  return showDatePicker(
    context: context,
    initialDate: date.isBefore(first)
        ? first
        : date.isAfter(today)
        ? today
        : date,
    firstDate: first,
    lastDate: today,
    helpText: context.tr('Choisir la date'),
    cancelText: context.tr('Annuler'),
    confirmText: context.tr('Valider'),
  );
}
