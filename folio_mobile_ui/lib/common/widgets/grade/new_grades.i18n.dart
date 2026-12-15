import 'package:i18n_extension/i18n_extension.dart';

extension Localization on String {
  static final _t = Translations.byLocale("hu-HU") +
      {
        "en-US": {
          "common": "Common",
          "uncommon": "Uncommon",
          "rare": "Rare",
          "epic": "Epic",
          "legendary": "Legendary",
          "new_grade": "New grade",
          "new_grades": "New grades",
          "tap_to_open": "Tap to open now!",
          "open_subtitle": "Tap to open...",
          "tap_to_unwrap": "Tap to unwrap!",
          "tap_to_close": "Tap to close",
          "tap_here_to_close": "Tap here to close",
          "new_grade_caps": "NEW GRADE",
          "tap_to_flip": "Tap to flip",
          "instant_reveal": "Instant reveal",
          "spinning": "Spinning...",
          "tap_to_spin": "Tap to spin!",
          "new_grade_arrived": "New grade arrived",
          "touch_to_reveal": "Touch to reveal",
          "preview_teacher": "Sample Teacher",
          "preview_desc": "Chapter Exam (Preview)",
          "preview_subject": "Mathematics",
        },
        "hu-HU": {
          "common": "Gyakori",
          "uncommon": "Nem gyakori",
          "rare": "Ritka",
          "epic": "Epikus",
          "legendary": "Legendás",
          "new_grade": "Új jegy",
          "new_grades": "Új jegyek",
          "tap_to_open": "Nyisd ki őket!",
          "open_subtitle": "Nyomd meg a kinyitáshoz...",
          "tap_to_unwrap": "Koppints a kibontáshoz!",
          "tap_to_close": "Koppints a bezáráshoz",
          "tap_here_to_close": "Koppints ide a bezáráshoz",
          "new_grade_caps": "ÚJ OSZTÁLYZAT",
          "tap_to_flip": "Koppints a megfordításhoz",
          "instant_reveal": "Azonnali felfedés",
          "spinning": "Pörgetés...",
          "tap_to_spin": "Koppints a pörgetéshez!",
          "new_grade_arrived": "Új jegy érkezett",
          "touch_to_reveal": "Érintsd meg a megjelenítéshez",
          "preview_teacher": "Teszt Tanár",
          "preview_desc": "Témazáró dolgozat (Előnézet)",
          "preview_subject": "Matematika",
        },
        "de-DE": {
          "common": "Gemeinsam",
          "uncommon": "Gelegentlich",
          "rare": "Selten",
          "epic": "Episch",
          "legendary": "Legendär",
          "new_grade": "Neue Note",
          "new_grades": "Neue Noten",
          "tap_to_open": "Tippen, um jetzt zu öffnen!",
          "open_subtitle": "Antippen zum Öffnen...",
          "tap_to_unwrap": "Tippen zum Auspacken!",
          "tap_to_close": "Tippen zum Schließen",
          "tap_here_to_close": "Hier tippen zum Schließen",
          "new_grade_caps": "NEUE NOTE",
          "tap_to_flip": "Tippen zum Umdrehen",
          "instant_reveal": "Sofort aufdecken",
          "spinning": "Dreht...",
          "tap_to_spin": "Tippen zum Drehen!",
          "new_grade_arrived": "Neue Note erhalten",
          "touch_to_reveal": "Berühren zum Aufdecken",
          "preview_teacher": "Testlehrer",
          "preview_desc": "Klassenarbeit (Vorschau)",
          "preview_subject": "Mathematik",
        }
      };

  String get i18n => localize(this, _t);
  String fill(List<Object> params) => localizeFill(this, params);
  String plural(int value) => localizePlural(value, this, _t);
  String version(Object modifier) => localizeVersion(modifier, this, _t);
}

