import 'package:i18n_extension/i18n_extension.dart';

extension Localization on String {
  static final _t = Translations.byLocale("hu-HU") +
      {
        "en-US": {
          "timetable": "Timetable",
          "empty": "No school this week!",
          "week": "Week",
          "error": "Failed to fetch timetable!",
          "empty_timetable": "Timetable is empty!",
          "break": "Break",
          "full_screen_timetable": "Full Screen Timetable",
          "show_breaks": "Show Breaks",
          "show_lesson_num": "Show Period Numbers",
          "show_exams_homework": "Exams and Homework",
          "custom_beta_banner":
              "BETA • Custom timetable (does not affect Grades or other tabs)",
          "custom_edit_btn": "Edit",
          "holiday_no_school": "%s — No school on this day",
        },
        "hu-HU": {
          "timetable": "Órarend",
          "empty": "Ezen a héten nincs iskola.",
          "week": "hét",
          "error": "Nem sikerült lekérni az órarendet!",
          "empty_timetable": "Az órarend üres!",
          "break": "Szünet",
          "full_screen_timetable": "Teljes képernyős órarend",
          "show_breaks": "Szünetek megjelenítése",
          "show_lesson_num": "Óraszámok megjelenítése",
          "show_exams_homework": "Dolgozatok és házik",
          "custom_beta_banner":
              "BETA • Egyéni órarend (jegyekre és más fülekre nincs hatással)",
          "custom_edit_btn": "Szerkesztés",
          "holiday_no_school": "%s — Nincs tanítás ezen a napon",
        },
        "de-DE": {
          "timetable": "Zeitplan",
          "empty": "Keine Schule diese Woche.",
          "week": "Woche",
          "error": "Der Fahrplan konnte nicht abgerufen werden!",
          "empty_timetable": "Der Zeitplan ist blank!",
          "break": "Pause",
          "full_screen_timetable": "Vollbildfahrplan",
          "show_breaks": "Pausen anzeigen",
          "show_lesson_num": "Stundennummern anzeigen",
          "show_exams_homework": "Referate und Hausaufgaben",
          "custom_beta_banner":
              "BETA • Eigener Stundenplan (gilt nicht für Noten oder andere Tabs)",
          "custom_edit_btn": "Bearbeiten",
          "holiday_no_school": "%s — Heute kein Unterricht",
        },
      };

  String get i18n => localize(this, _t);
  String fill(List<Object> params) => localizeFill(this, params);
  String plural(int value) => localizePlural(value, this, _t);
  String version(Object modifier) => localizeVersion(modifier, this, _t);
}

