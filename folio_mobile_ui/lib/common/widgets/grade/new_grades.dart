// ignore_for_file: use_build_context_synchronously

import 'package:flutter/material.dart';
import 'package:folio/models/settings.dart';
import 'package:folio/theme/colors/colors.dart';
import 'package:folio_kreta_api/models/grade.dart';
import 'package:folio_kreta_api/providers/grade_provider.dart';
import 'package:folio_mobile_ui/common/widgets/grade/surprise_grade.dart';
import 'package:provider/provider.dart';

import 'new_grades.i18n.dart';

class NewGradesSurprise extends StatelessWidget {
  const NewGradesSurprise(this.grades, {super.key, this.censored = false});

  final List<Grade> grades;
  final bool censored;

  IconData _iconForStyle(String style) {
    switch (style) {
      case 'gift_box':
        return Icons.card_giftcard_rounded;
      case 'card_flip':
        return Icons.style_rounded;
      case 'scratch':
        return Icons.auto_fix_high_rounded;
      case 'slot_spin':
        return Icons.casino_rounded;
      case 'minimal_burst':
        return Icons.auto_awesome_rounded;
      case 'backpack':
      default:
        return Icons.backpack_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsProvider>(context);
    final cs = Theme.of(context).colorScheme;

    return Material(
      type: MaterialType.transparency,
      child: Padding(
        padding: const EdgeInsets.only(left: 4.0, right: 4.0, top: 2.0),
        child: Container(
          decoration: BoxDecoration(
            color: cs.secondaryContainer.withValues(alpha: 0.65),
            borderRadius: BorderRadius.circular(18.0),
          ),
          child: ListTile(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18.0),
            ),
            visualDensity: VisualDensity.compact,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14.0, vertical: 4.0),
            onTap: () => openingFun(context),
            minLeadingWidth: 48,
            leading: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: cs.primary.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(13.0),
              ),
              child: Icon(
                _iconForStyle(settings.surpriseGradeStyle),
                size: 26.0,
                color: cs.primary,
              ),
            ),
            title: censored
                ? Wrap(
                    children: [
                      Container(
                        width: 85,
                        height: 15,
                        decoration: BoxDecoration(
                          color:
                              AppColors.of(context).text.withValues(alpha: .85),
                          borderRadius: BorderRadius.circular(8.0),
                        ),
                      ),
                    ],
                  )
                : Text(
                    grades.length == 1 ? "new_grade".i18n : "new_grades".i18n,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: cs.onSecondaryContainer,
                    ),
                  ),
            subtitle: censored
                ? Wrap(
                    children: [
                      Container(
                        width: 125,
                        height: 10,
                        decoration: BoxDecoration(
                          color:
                              AppColors.of(context).text.withValues(alpha: .45),
                          borderRadius: BorderRadius.circular(8.0),
                        ),
                      ),
                    ],
                  )
                : Text(
                    "tap_to_open".i18n,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w500,
                      color: cs.onSecondaryContainer.withValues(alpha: 0.72),
                    ),
                  ),
            trailing: censored
                ? Wrap(
                    children: [
                      Container(
                        width: 25,
                        height: 25,
                        decoration: BoxDecoration(
                          color:
                              AppColors.of(context).text.withValues(alpha: .45),
                          borderRadius: BorderRadius.circular(25.0),
                        ),
                      ),
                    ],
                  )
                : Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10.0, vertical: 5.0),
                    decoration: BoxDecoration(
                      color: cs.primary,
                      borderRadius: BorderRadius.circular(12.0),
                    ),
                    child: Text(
                      "${grades.length}x",
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15.0,
                        color: cs.onPrimary,
                      ),
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  void openingFun(BuildContext context) {
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    if (!settings.gradeOpeningFun) return;

    final gradeProvider = Provider.of<GradeProvider>(context, listen: false);

    final newGrades = gradeProvider.grades
        .where((element) => element.date.isAfter(gradeProvider.lastSeenDate))
        .toList();
    newGrades.sort((a, b) => a.date.compareTo(b.date));
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Future.delayed(const Duration(milliseconds: 100));
      for (final grade in newGrades) {
        await showDialog(
          context: context,
          builder: (context) => SurpriseGrade(grade),
          useRootNavigator: true,
          barrierDismissible: false,
          barrierColor: Colors.transparent,
          useSafeArea: false,
        );
        await Future.delayed(const Duration(milliseconds: 240));
      }
      await gradeProvider.seenAll();
    });
  }
}
