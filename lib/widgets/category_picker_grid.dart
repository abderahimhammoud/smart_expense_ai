import '../language.dart';

import 'package:flutter/material.dart';

import '../models/app_category.dart';
import '../theme/app_theme.dart';
import '../theme/category_style.dart';

class CategoryPickerGrid extends StatelessWidget {
  const CategoryPickerGrid({
    super.key,
    required this.selected,
    required this.onChanged,
    this.categories = AppCategory.names,
  });
  final List<String> categories;
  final String selected;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelMedium!.copyWith(
      letterSpacing: 0,
      fontSize: MediaQuery.sizeOf(context).width < 380 ? 11 : 12,
      color: categoryForegroundColor,
      fontWeight: FontWeight.w600,
    );
    return LayoutBuilder(
      builder: (context, box) {
        final scale = MediaQuery.textScalerOf(context);
        final columns = box.maxWidth >= 4 * scale.scale(74) + 3 * kSpace8
            ? 4
            : box.maxWidth >= 2 * scale.scale(64) + kSpace8
            ? 2
            : 1;
        final width = (box.maxWidth - (columns - 1) * kSpace8) / columns;
        return Wrap(
          spacing: kSpace8,
          runSpacing: kSpace8,
          children: [
            for (final name in categories)
              Semantics(
                button: true,
                selected: name == selected,
                child: Material(
                  color: categoryBackgroundColor(name),
                  borderRadius: AppRadii.field,
                  child: InkWell(
                    borderRadius: AppRadii.field,
                    onTap: () {
                      if (selected != name) AppMotion.feedback(context);
                      onChanged(name);
                    },
                    child: AnimatedContainer(
                      curve: AppMotion.enter,
                      duration: AppMotion.duration(context),
                      width: width,
                      decoration: BoxDecoration(
                        borderRadius: AppRadii.field,
                        border: Border.all(
                          width: 2,
                          color: selected == name
                              ? categoryForegroundColor
                              : Colors.transparent,
                        ),
                      ),
                      padding: const EdgeInsets.symmetric(
                        vertical: kSpace8,
                        horizontal: kSpace4,
                      ),
                      child: Column(
                        children: [
                          Stack(
                            alignment: Alignment.center,
                            children: [
                              Center(
                                child: AnimatedScale(
                                  scale:
                                      selected == name &&
                                          !AppMotion.reduced(context)
                                      ? 1.08
                                      : 1,
                                  curve: AppMotion.enter,
                                  duration: AppMotion.duration(
                                    context,
                                    AppMotion.fast,
                                  ),
                                  child: Icon(
                                    categoryIcon(name),
                                    color: categoryForegroundColor,
                                  ),
                                ),
                              ),
                              if (selected == name)
                                const Positioned(
                                  right: 0,
                                  top: 0,
                                  child: Icon(
                                    Icons.check_circle,
                                    size: 16,
                                    color: categoryForegroundColor,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: kSpace4),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              context.tr(name),
                              style: style,
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
