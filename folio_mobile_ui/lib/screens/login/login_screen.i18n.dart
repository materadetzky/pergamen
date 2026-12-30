import 'package:i18n_extension/i18n_extension.dart';

extension Localization on String {
  static final _t = Translations.byLocale("hu-HU") +
      {
        "en-US": {
          "username": "Username",
          "usernameHint": "Student ID number",
          "password": "Password",
          "passwordHint": "Date of birth",
          "school": "School",
          "select_school": "Select your school",
          "school_search_hint": "Search for a school...",
          "school_type_hint": "Type at least 3 characters",
          "school_no_results": "No results",
          "login": "Log in",
          "welcome": "Welcome, %s!",
          "missing_fields": "Missing Fields!",
          "invalid_grant":
              // "Invalid Username/Password! (Try adding spaces after Username)",
              "Invalid Username/Password!",
          "error": "Failed to log in.",
          "schools_error": "Failed to get schools.",
          "login_w_kreten": "Log in with your e-KRÉTA account to continue!",
          "privacy": "Privacy Policy",
          "welcome_title_1": "This is your home",
          "welcome_text_1":
              "In the day view, you'll find everything you need: your timetable, your tasks, your assignments and your unread messages, all in one place.",
          "welcome_title_2":
              "You can see your deteriorating tendency in ten different ways",
          "welcome_text_2":
              "You will see so many statistics that 8 years of elementary maths will not be enough to comprehend it.",
          "welcome_title_3":
              "Follow your goals and turn maths one into maths five.",
          "welcome_text_3":
              "Set your target and we'll tell you how many grades you should get. You even get confetti when you reach your goal.",
          "welcome_title_4": "Take as many notes as you want.",
          "welcome_text_4":
              "You can also organise your notes by lesson in the built-in notebook, so you can find everything in one app.",
          "login_w_kreta_acc": "Log in with e-KRÉTA",
          "demo_login": "Try demo mode",
          "firka_title_1": "Welcome to Pergamen!",
          "firka_sub_1":
              "The e-KRÉTA client you'll actually enjoy using — fast, modern, and open-source.",
          "firka_title_2": "Clear grades & rich statistics",
          "firka_sub_2":
              "Track your grade trends on interactive charts, simulate ghost grades, and set goals.",
          "firka_title_3": "Your timetable at a glance",
          "firka_sub_3":
              "Live lesson tracking, custom timetable, break countdowns, and Home Screen widgets.",
          "firka_title_4": "Make it truly yours",
          "firka_sub_4":
              "Themes, custom icons, subject renaming, streaks, and more — tilt your phone!",
          "privacy_prefix": "By logging in, you accept the ",
          "privacy_suffix": ".",
        },
        "hu-HU": {
          "username": "Felhasználónév",
          "usernameHint": "Oktatási azonosító",
          "password": "Jelszó",
          "passwordHint": "Születési dátum",
          "school": "Iskola",
          "select_school": "Válaszd ki az iskoládat",
          "school_search_hint": "Iskola keresése...",
          "school_type_hint": "Írj be legalább 3 karaktert",
          "school_no_results": "Nincs találat",
          "login": "Bejelentkezés",
          "welcome": "Üdv, %s!",
          "missing_fields": "Hiányzó adatok!",
          "invalid_grant":
              // "Helytelen Felhasználónév/Jelszó! (Próbálj szóközöket írni a Felhasználónév után)",
              "Helytelen Felhasználónév/Jelszó!",
          "error": "Sikertelen bejelentkezés.",
          "schools_error": "Nem sikerült lekérni az iskolákat.",
          "login_w_kreten":
              "Jelentkezz be az e-KRÉTA fiókoddal a folytatáshoz!",
          "privacy": "Adatkezelési tájékoztató",
          "welcome_title_1": "Ez a te kis otthonod",
          "welcome_text_1":
              "A nap nézetben mindent megtalálsz, amire éppen szükséged van: az órarended, a feladataid, a számonkéréseid és az olvasatlan üzeneteid, egy helyen.",
          "welcome_title_2": "A romló tendenciádat tízféle képpen láthatod",
          "welcome_text_2":
              "Annyi statisztikát láthatsz, hogy a 8 általánosos matek nem lesz elég a kisilabizálására.",
          "welcome_title_3":
              "Kövesd a céljaidat, és legyen a matek egyesből matek ötös.",
          "welcome_text_3":
              "Állítsd be a célodat, és mi megmondjuk, hány jegyet kell szerezned. Még konfetti is van a cél elérésekor.",
          "welcome_title_4": "Füzetelj annyit, amennyit csak szeretnél.",
          "welcome_text_4":
              "A beépített jegyzetfüzetbe órák szerint is rendezheted a jegyzeteidet, így mindent megtalálsz egy appban.",
          "login_w_kreta_acc": "Bejelentkezés e-KRÉTA fiókkal",
          "demo_login": "Demo mód kipróbálása",
          "firka_title_1": "Üdvözlünk a Pergamenben!",
          "firka_sub_1":
              "Az e-KRÉTA kliens, amit tényleg élmény használni — gyors, modern és nyílt forráskódú.",
          "firka_title_2": "Átlátható jegyek és átlagok",
          "firka_sub_2":
              "Kövesd a jegyeid alakulását grafikonokon, számolj szellem-jegyekkel és tűzz ki célokat.",
          "firka_title_3": "Órarend egyetlen pillantásra",
          "firka_sub_3":
              "Élő órakövetés, egyéni órarend, szünet-visszaszámláló és kezdőképernyő widgetek.",
          "firka_title_4": "Tedd teljesen a magadévá",
          "firka_sub_4":
              "Témák, egyedi ikonok, tantárgy-átnevezés, streak és még sok más — döntsd meg a telefont!",
          "privacy_prefix": "A bejelentkezéssel elfogadod az ",
          "privacy_suffix": " feltételeit.",
        },
        "de-DE": {
          "username": "Benutzername",
          "usernameHint": "Ausbildung ID",
          "password": "Passwort",
          "passwordHint": "Geburtsdatum",
          "school": "Schule",
          "select_school": "Wähle deine Schule aus",
          "school_search_hint": "Schule suchen...",
          "school_type_hint": "Mindestens 3 Zeichen eingeben",
          "school_no_results": "Keine Ergebnisse",
          "login": "Einloggen",
          "welcome": "Wilkommen, %s!",
          "missing_fields": "Fehlende Felder!",
          "invalid_grant": "Ungültiger Benutzername/Passwort!",
          "error": "Anmeldung fehlgeschlagen.",
          "schools_error": "Keine Schulen gefunden.",
          "login_w_kreten":
              "Melden Sie sich mit Ihrem e-KRÉTA-Konto an, um fortzufahren!",
          "privacy": "Datenschutzrichtlinie",
          //TODO: translate to german, waiting for translator
          "welcome_title_1": "This is your home",
          "welcome_text_1":
              "In the day view, you'll find everything you need: your timetable, your tasks, your assignments and your unread messages, all in one place.",
          "welcome_title_2":
              "You can see your deteriorating tendency in ten different ways",
          "welcome_text_2":
              "You will see so many statistics that 8 years of elementary maths will not be enough to comprehend it.",
          "welcome_title_3":
              "Follow your goals and turn maths one into maths five.",
          "welcome_text_3":
              "Set your target and we'll tell you how many grades you should get. You even get confetti when you reach your goal.",
          "welcome_title_4": "Take as many notes as you want.",
          "welcome_text_4":
              "You can also organise your notes by lesson in the built-in notebook, so you can find everything in one app.",
          "login_w_kreta_acc": "Mit e-KRÉTA-Konto anmelden",
          "demo_login": "Demo-Modus ausprobieren",
          "firka_title_1": "Willkommen bei Pergamen!",
          "firka_sub_1":
              "Der e-KRÉTA-Client, der wirklich Spaß macht — schnell, modern und Open-Source.",
          "firka_title_2": "Übersichtliche Noten & Schnitte",
          "firka_sub_2":
              "Verfolge deinen Notenverlauf in Diagrammen, simuliere Noten und setze Ziele.",
          "firka_title_3": "Dein Stundenplan auf einen Blick",
          "firka_sub_3":
              "Live-Stunden, eigener Stundenplan, Ferien-Countdown und Startbildschirm-Widgets.",
          "firka_title_4": "Mach es ganz zu deinem",
          "firka_sub_4":
              "Themen, eigene Icons, Fächer umbenennen, Streaks und mehr — neige dein Handy!",
          "privacy_prefix": "Mit der Anmeldung akzeptierst du die ",
          "privacy_suffix": ".",
        },
      };

  String get i18n => localize(this, _t);
  String fill(List<Object> params) => localizeFill(this, params);
  String plural(int value) => localizePlural(value, this, _t);
  String version(Object modifier) => localizeVersion(modifier, this, _t);
}

