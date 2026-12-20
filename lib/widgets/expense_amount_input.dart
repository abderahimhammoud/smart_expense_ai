import '../language.dart';
import '../utils/input_normalization.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import '../utils/validators.dart';

class ExpenseAmountInput extends StatelessWidget {
  const ExpenseAmountInput({
    super.key,
    required this.controller,
    this.autofocus = false,
  });
  final TextEditingController controller;
  final bool autofocus;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final border = OutlineInputBorder(
      borderRadius: AppRadii.card,
      borderSide: BorderSide(color: theme.colorScheme.outline),
    );
    return TextFormField(
      key: const ValueKey('expense-amount'),
      controller: controller,
      textDirection: TextDirection.ltr,
      inputFormatters: [
        TextInputFormatter.withFunction((previous, next) {
          if (!next.composing.isCollapsed) return next;
          final text = normalizeDigits(next.text).replaceAll('٫', '.');
          return next.copyWith(text: text);
        }),
      ],
      autofocus: autofocus,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textInputAction: TextInputAction.done,
      style: theme.textTheme.displaySmall?.copyWith(
        fontSize: 36,
        fontWeight: FontWeight.bold,
      ),
      decoration: InputDecoration(
        filled: true,
        fillColor: theme.colorScheme.surface,
        labelText: context.tr('Montant'),
        floatingLabelBehavior: FloatingLabelBehavior.always,
        labelStyle: theme.textTheme.titleMedium,
        hintText: '0,00',
        hintStyle: theme.textTheme.displaySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
        suffixIcon: ValueListenableBuilder(
          valueListenable: controller,
          builder: (context, value, child) => AnimatedScale(
            scale: value.text.isEmpty || AppMotion.reduced(context) ? 1 : 1.05,
            curve: AppMotion.enter,
            duration: AppMotion.duration(context, AppMotion.fast),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: kSpace16),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: Text('MAD', style: theme.textTheme.titleMedium),
              ),
            ),
          ),
        ),
        enabledBorder: border,
        focusedBorder: border.copyWith(
          borderSide: BorderSide(color: theme.colorScheme.primary, width: 2),
        ),
        errorBorder: border.copyWith(
          borderSide: BorderSide(color: theme.colorScheme.error),
        ),
        focusedErrorBorder: border.copyWith(
          borderSide: BorderSide(color: theme.colorScheme.error, width: 2),
        ),
        errorMaxLines: 8,
      ),
      validator: (value) => context
          .validation(Validators.validateAmount(value))
          ?.replaceAll(' DH', ' MAD'),
    );
  }
}
