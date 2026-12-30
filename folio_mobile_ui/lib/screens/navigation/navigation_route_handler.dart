import 'package:animations/animations.dart';
import 'package:flutter/material.dart';
import 'package:folio_mobile_ui/common/liquid_glass/ios_liquid_glass_widgets.dart';
import 'package:folio_mobile_ui/pages/absences/absences_page.dart';
import 'package:folio_mobile_ui/pages/grades/grades_page.dart';
import 'package:folio_mobile_ui/pages/home/home_page.dart';
import 'package:folio_mobile_ui/pages/messages/messages_page.dart';
import 'package:folio_mobile_ui/pages/notes/notes_page.dart';
import 'package:folio_mobile_ui/pages/timetable/timetable_page.dart';

Route navigationRouteHandler(RouteSettings settings, {bool instant = false}) {
  switch (settings.name) {
    case "home":
      return navigationPageRoute((context) => const HomePage(),
          instant: instant);
    case "grades":
      return navigationPageRoute((context) => const GradesPage(),
          instant: instant);
    case "timetable":
      return navigationPageRoute((context) => const TimetablePage(),
          instant: instant);
    case "notes":
      return navigationPageRoute((context) => const NotesPage(),
          instant: instant);
    case "absences":
      return navigationPageRoute((context) => const AbsencesPage(),
          instant: instant);
    case "messages":
      return navigationPageRoute((context) => const MessagesPage(),
          instant: instant);
    default:
      return navigationPageRoute((context) => const HomePage(),
          instant: instant);
  }
}

Route navigationPageRoute(
  Widget Function(BuildContext) builder, {
  bool instant = false,
}) {
  if (instant) {
    return PageRouteBuilder(
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
      pageBuilder: (context, _, __) => builder(context),
    );
  }
  return PageRouteBuilder(
    pageBuilder: (context, _, __) => builder(context),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (isIosLiquidGlassEnabled(context, listen: false)) {
        return child;
      }
      return FadeThroughTransition(
        fillColor: Theme.of(context).scaffoldBackgroundColor,
        animation: animation,
        secondaryAnimation: secondaryAnimation,
        child: child,
      );
    },
  );
}
