import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:folio/models/icon_pack.dart';
import 'package:folio/models/settings.dart';
import 'package:folio/utils/format.dart';
import 'package:folio_kreta_api/models/subject.dart';
import 'package:provider/provider.dart';

typedef SubjectIconVariants = Map<IconPack, IconData>;

class SubjectIconData {
  final SubjectIconVariants data;
  final String name; // for iOS live activities compatibility

  SubjectIconData({
    this.data = const {
      IconPack.material: Icons.widgets_outlined,
      IconPack.rounded: Icons.widgets_rounded,
      IconPack.cupertino: CupertinoIcons.square_grid_2x2,
      IconPack.playful: Icons.auto_awesome_rounded,
      IconPack.minimal: Icons.grid_view_sharp,
      IconPack.academic: Icons.class_outlined,
    },
    this.name = "square.grid.2x2",
  });
}

SubjectIconVariants createIcon({
  required IconData material,
  IconData? rounded,
  IconData? cupertino,
  IconData? playful,
  IconData? minimal,
  IconData? academic,
}) {
  return {
    IconPack.material: material,
    IconPack.rounded: rounded ?? material,
    IconPack.cupertino: cupertino ?? material,
    IconPack.playful: playful ?? rounded ?? material,
    IconPack.minimal: minimal ?? material,
    IconPack.academic: academic ?? material,
  };
}

class SubjectIcon {
  static String resolveName({GradeSubject? subject, String? subjectName}) =>
      _resolve(subject: subject, subjectName: subjectName).name;

  static IconData resolveVariant({
    GradeSubject? subject,
    String? subjectName,
    required BuildContext context,
    IconPack? overridePack,
  }) {
    final pack = overridePack ??
        Provider.of<SettingsProvider>(context, listen: false).iconPack;
    final variants = _resolve(subject: subject, subjectName: subjectName).data;
    return variants[pack] ?? variants[IconPack.material] ?? Icons.widgets_outlined;
  }

  static SubjectIconData _resolve(
      {GradeSubject? subject, String? subjectName}) {
    assert(!(subject == null && subjectName == null));

    String name = (subject?.name ?? subjectName ?? "")
        .toLowerCase()
        .specialChars()
        .trim();
    String category =
        subject?.category.description.toLowerCase().specialChars() ?? "";

    if (RegExp("mate(k|matika)").hasMatch(name) || category == "matematika") {
      return SubjectIconData(
        data: createIcon(
          material: Icons.calculate_outlined,
          rounded: Icons.calculate_rounded,
          cupertino: CupertinoIcons.function,
          playful: Icons.pie_chart_rounded,
          minimal: Icons.functions_sharp,
          academic: Icons.square_foot_rounded,
        ),
        name: "function",
      );
    } else if (RegExp("magyar nyelv|nyelvtan").hasMatch(name)) {
      return SubjectIconData(
        data: createIcon(
          material: Icons.spellcheck_outlined,
          rounded: Icons.spellcheck_rounded,
          cupertino: CupertinoIcons.textformat_alt,
          playful: Icons.edit_note_rounded,
          minimal: Icons.text_fields_sharp,
          academic: Icons.history_edu_rounded,
        ),
        name: "textformat.alt",
      );
    } else if (RegExp("irodalom").hasMatch(name)) {
      return SubjectIconData(
        data: createIcon(
          material: Icons.menu_book_outlined,
          rounded: Icons.menu_book_rounded,
          cupertino: CupertinoIcons.book_fill,
          playful: Icons.auto_stories_rounded,
          minimal: Icons.book_sharp,
          academic: Icons.library_books_rounded,
        ),
        name: "book",
      );
    } else if (RegExp("tor(i|tenelem)").hasMatch(name)) {
      return SubjectIconData(
        data: createIcon(
          material: Icons.explore_outlined,
          rounded: Icons.explore_rounded,
          cupertino: CupertinoIcons.compass,
          playful: Icons.castle_rounded,
          minimal: Icons.hourglass_bottom_sharp,
          academic: Icons.account_balance_rounded,
        ),
        name: "safari",
      );
    } else if (RegExp("foldrajz").hasMatch(name)) {
      return SubjectIconData(
        data: createIcon(
          material: Icons.public_outlined,
          rounded: Icons.public_rounded,
          cupertino: CupertinoIcons.globe,
          playful: Icons.terrain_rounded,
          minimal: Icons.map_sharp,
          academic: Icons.travel_explore_rounded,
        ),
        name: "map",
      );
    } else if (RegExp("rajz|muvtori|muveszet|vizualis").hasMatch(name)) {
      return SubjectIconData(
        data: createIcon(
          material: Icons.palette_outlined,
          rounded: Icons.palette_rounded,
          cupertino: CupertinoIcons.paintbrush_fill,
          playful: Icons.color_lens_rounded,
          minimal: Icons.brush_sharp,
          academic: Icons.draw_rounded,
        ),
        name: "paintbrush",
      );
    } else if (RegExp("fizika").hasMatch(name)) {
      return SubjectIconData(
        data: createIcon(
          material: Icons.emoji_objects_outlined,
          rounded: Icons.emoji_objects_rounded,
          cupertino: CupertinoIcons.lightbulb_fill,
          playful: Icons.rocket_launch_rounded,
          minimal: Icons.bolt_sharp,
          academic: Icons.hub_rounded,
        ),
        name: "lightbulb",
      );
    } else if (RegExp("^enek|zene|szolfezs|zongora|korus").hasMatch(name)) {
      return SubjectIconData(
        data: createIcon(
          material: Icons.music_note_outlined,
          rounded: Icons.music_note_rounded,
          cupertino: CupertinoIcons.music_note_2,
          playful: Icons.headphones_rounded,
          minimal: Icons.audiotrack_sharp,
          academic: Icons.piano_rounded,
        ),
        name: "music.note",
      );
    } else if (RegExp("^tes(i|tneveles)|sport|edzeselmelet").hasMatch(name)) {
      return SubjectIconData(
        data: createIcon(
          material: Icons.sports_soccer_outlined,
          rounded: Icons.sports_soccer_rounded,
          cupertino: CupertinoIcons.sportscourt_fill,
          playful: Icons.emoji_events_rounded,
          minimal: Icons.directions_run_sharp,
          academic: Icons.fitness_center_rounded,
        ),
        name: "sportscourt",
      );
    } else if (RegExp("kemia").hasMatch(name)) {
      return SubjectIconData(
        data: createIcon(
          material: Icons.science_outlined,
          rounded: Icons.science_rounded,
          cupertino: CupertinoIcons.lab_flask_solid,
          playful: Icons.bubble_chart_rounded,
          minimal: Icons.biotech_sharp,
          academic: Icons.science_rounded,
        ),
        name: "testtube.2",
      );
    } else if (RegExp("biologia").hasMatch(name)) {
      return SubjectIconData(
        data: createIcon(
          material: Icons.pets_outlined,
          rounded: Icons.pets_rounded,
          cupertino: CupertinoIcons.leaf_arrow_circlepath,
          playful: Icons.spa_rounded,
          minimal: Icons.coronavirus_sharp,
          academic: Icons.biotech_rounded,
        ),
        name: "pawprint",
      );
    } else if (RegExp(
            "kornyezet|termeszet ?(tudomany|ismeret)|hon( es nep)?ismeret")
        .hasMatch(name)) {
      return SubjectIconData(
        data: createIcon(
          material: Icons.eco_outlined,
          rounded: Icons.eco_rounded,
          cupertino: CupertinoIcons.tree,
          playful: Icons.forest_rounded,
          minimal: Icons.park_sharp,
          academic: Icons.nature_people_rounded,
        ),
        name: "arrow.3.trianglepath",
      );
    } else if (RegExp("(hit|erkolcs)tan|vallas|etika|bibliaismeret")
        .hasMatch(name)) {
      return SubjectIconData(
        data: createIcon(
          material: Icons.favorite_border_outlined,
          rounded: Icons.favorite_rounded,
          cupertino: CupertinoIcons.heart_fill,
          playful: Icons.volunteer_activism_rounded,
          minimal: Icons.favorite_sharp,
          academic: Icons.balance_rounded,
        ),
        name: "heart",
      );
    } else if (RegExp("penzugy").hasMatch(name)) {
      return SubjectIconData(
        data: createIcon(
          material: Icons.savings_outlined,
          rounded: Icons.savings_rounded,
          cupertino: CupertinoIcons.money_dollar_circle_fill,
          playful: Icons.monetization_on_rounded,
          minimal: Icons.payments_sharp,
          academic: Icons.trending_up_rounded,
        ),
        name: "dollarsign",
      );
    } else if (RegExp("informatika|szoftver|iroda|digitalis").hasMatch(name)) {
      return SubjectIconData(
        data: createIcon(
          material: Icons.computer_outlined,
          rounded: Icons.computer_rounded,
          cupertino: CupertinoIcons.desktopcomputer,
          playful: Icons.memory_rounded,
          minimal: Icons.laptop_sharp,
          academic: Icons.devices_rounded,
        ),
        name: "laptopcomputer",
      );
    } else if (RegExp("prog").hasMatch(name)) {
      return SubjectIconData(
        data: createIcon(
          material: Icons.code_outlined,
          rounded: Icons.code_rounded,
          cupertino: CupertinoIcons.chevron_left_slash_chevron_right,
          playful: Icons.data_object_rounded,
          minimal: Icons.terminal_sharp,
          academic: Icons.integration_instructions_rounded,
        ),
        name: "chevron.left.forwardslash.chevron.right",
      );
    } else if (RegExp("halozat").hasMatch(name)) {
      return SubjectIconData(
        data: createIcon(
          material: Icons.wifi_tethering_outlined,
          rounded: Icons.wifi_tethering_rounded,
          cupertino: CupertinoIcons.wifi,
          playful: Icons.lan_rounded,
          minimal: Icons.router_sharp,
          academic: Icons.dns_rounded,
        ),
        name: "antenna.radiowaves.left.and.right",
      );
    } else if (RegExp("szinhaz").hasMatch(name)) {
      return SubjectIconData(
        data: createIcon(
          material: Icons.theater_comedy_outlined,
          rounded: Icons.theater_comedy_rounded,
          cupertino: CupertinoIcons.sparkles,
          playful: Icons.celebration_rounded,
          minimal: Icons.theater_comedy_sharp,
          academic: Icons.stadium_rounded,
        ),
        name: "hifispeaker",
      );
    } else if (RegExp("film|media").hasMatch(name)) {
      return SubjectIconData(
        data: createIcon(
          material: Icons.theaters_outlined,
          rounded: Icons.theaters_rounded,
          cupertino: CupertinoIcons.film_fill,
          playful: Icons.movie_creation_rounded,
          minimal: Icons.videocam_sharp,
          academic: Icons.camera_roll_rounded,
        ),
        name: "film",
      );
    } else if (RegExp("elektro(tech)?nika").hasMatch(name)) {
      return SubjectIconData(
        data: createIcon(
          material: Icons.electrical_services_outlined,
          rounded: Icons.electrical_services_rounded,
          cupertino: CupertinoIcons.bolt_fill,
          playful: Icons.electric_bolt_rounded,
          minimal: Icons.power_sharp,
          academic: Icons.cable_rounded,
        ),
        name: "bolt",
      );
    } else if (RegExp("gepesz|mernok|ipar").hasMatch(name)) {
      return SubjectIconData(
        data: createIcon(
          material: Icons.precision_manufacturing_outlined,
          rounded: Icons.precision_manufacturing_rounded,
          cupertino: CupertinoIcons.gear_alt_fill,
          playful: Icons.smart_toy_rounded,
          minimal: Icons.settings_sharp,
          academic: Icons.architecture_rounded,
        ),
        name: "wrench",
      );
    } else if (RegExp("technika").hasMatch(name)) {
      return SubjectIconData(
        data: createIcon(
          material: Icons.build_outlined,
          rounded: Icons.build_rounded,
          cupertino: CupertinoIcons.hammer_fill,
          playful: Icons.handyman_rounded,
          minimal: Icons.construction_sharp,
          academic: Icons.engineering_rounded,
        ),
        name: "hammer",
      );
    } else if (RegExp("tanc").hasMatch(name)) {
      return SubjectIconData(
        data: createIcon(
          material: Icons.speaker_outlined,
          rounded: Icons.nightlife_rounded,
          cupertino: CupertinoIcons.music_mic,
          playful: Icons.music_video_rounded,
          minimal: Icons.graphic_eq_sharp,
          academic: Icons.spatial_audio_rounded,
        ),
        name: "music.mic",
      );
    } else if (RegExp("filozofia").hasMatch(name)) {
      return SubjectIconData(
        data: createIcon(
          material: Icons.psychology_outlined,
          rounded: Icons.psychology_rounded,
          cupertino: CupertinoIcons.bubble_left_bubble_right_fill,
          playful: Icons.self_improvement_rounded,
          minimal: Icons.forum_sharp,
          academic: Icons.school_rounded,
        ),
        name: "bubble.left",
      );
    } else if (RegExp("osztaly(fonoki|kozosseg)|kozossegi|neveles")
            .hasMatch(name) ||
        name == "ofo") {
      return SubjectIconData(
        data: createIcon(
          material: Icons.groups_outlined,
          rounded: Icons.groups_rounded,
          cupertino: CupertinoIcons.person_3_fill,
          playful: Icons.diversity_3_rounded,
          minimal: Icons.people_sharp,
          academic: Icons.supervisor_account_rounded,
        ),
        name: "person.3",
      );
    } else if (RegExp("gazdasag").hasMatch(name)) {
      return SubjectIconData(
        data: createIcon(
          material: Icons.account_balance_outlined,
          rounded: Icons.account_balance_rounded,
          cupertino: CupertinoIcons.chart_pie_fill,
          playful: Icons.insights_rounded,
          minimal: Icons.analytics_sharp,
          academic: Icons.business_center_rounded,
        ),
        name: "chart.pie",
      );
    } else if (RegExp("szorgalom").hasMatch(name)) {
      return SubjectIconData(
        data: createIcon(
          material: Icons.verified_outlined,
          rounded: Icons.verified_rounded,
          cupertino: CupertinoIcons.checkmark_seal_fill,
          playful: Icons.workspace_premium_rounded,
          minimal: Icons.military_tech_sharp,
          academic: Icons.stars_rounded,
        ),
        name: "checkmark.seal",
      );
    } else if (RegExp("magatartas").hasMatch(name)) {
      return SubjectIconData(
        data: createIcon(
          material: Icons.emoji_people_outlined,
          rounded: Icons.sentiment_very_satisfied_rounded,
          cupertino: CupertinoIcons.smiley_fill,
          playful: Icons.mood_rounded,
          minimal: Icons.face_sharp,
          academic: Icons.handshake_rounded,
        ),
        name: "face.smiling",
      );
    } else if (RegExp(
            "angol|nemet|francia|olasz|orosz|spanyol|latin|kinai|nyelv")
        .hasMatch(name)) {
      return SubjectIconData(
        data: createIcon(
          material: Icons.translate_outlined,
          rounded: Icons.translate_rounded,
          cupertino: CupertinoIcons.captions_bubble_fill,
          playful: Icons.chat_rounded,
          minimal: Icons.language_sharp,
          academic: Icons.g_translate_rounded,
        ),
        name: "globe",
      );
    } else if (RegExp("linux").hasMatch(name)) {
      return SubjectIconData(
        data: createIcon(
          material: Icons.terminal_rounded,
          rounded: Icons.terminal_rounded,
          cupertino: CupertinoIcons.command,
          playful: Icons.developer_board_rounded,
          minimal: Icons.dvr_sharp,
          academic: Icons.storage_rounded,
        ),
      );
    } else if (RegExp("adatbazis").hasMatch(name)) {
      return SubjectIconData(
        data: createIcon(
          material: Icons.table_chart_outlined,
          rounded: Icons.table_chart_rounded,
          cupertino: CupertinoIcons.table_fill,
          playful: Icons.dataset_rounded,
          minimal: Icons.view_list_sharp,
          academic: Icons.schema_rounded,
        ),
        name: "table.badge.more",
      );
    } else if (RegExp("asztali alkalmazasok").hasMatch(name)) {
      return SubjectIconData(
        data: createIcon(
          material: Icons.desktop_windows_outlined,
          rounded: Icons.desktop_windows_rounded,
          cupertino: CupertinoIcons.macwindow,
          playful: Icons.web_asset_rounded,
          minimal: Icons.window_sharp,
          academic: Icons.monitor_rounded,
        ),
        name: "macwindow",
      );
    } else if (RegExp("projekt").hasMatch(name)) {
      return SubjectIconData(
        data: createIcon(
          material: Icons.groups_3_outlined,
          rounded: Icons.groups_3_rounded,
          cupertino: CupertinoIcons.person_2_square_stack_fill,
          playful: Icons.extension_rounded,
          minimal: Icons.account_tree_sharp,
          academic: Icons.assignment_turned_in_rounded,
        ),
        name: "person.3.fill",
      );
    }

    return SubjectIconData();
  }
}

class ShortSubject {
  static String resolve({GradeSubject? subject, String? subjectName}) {
    assert(!(subject == null && subjectName == null));

    String name = (subject?.name ?? subjectName ?? "")
        .toLowerCase()
        .specialChars()
        .trim();

    if (RegExp("magyar irodalom").hasMatch(name)) {
      return "Irodalom";
    } else if (RegExp("magyar nyelv").hasMatch(name)) {
      return "Nyelvtan";
    } else if (RegExp("matematika").hasMatch(name)) {
      return "Matek";
    } else if (RegExp("digitalis kultura").hasMatch(name)) {
      return "Dig. kult.";
    } else if (RegExp("testneveles").hasMatch(name)) {
      return "Tesi";
    } else if (RegExp("tortenelem").hasMatch(name)) {
      return "Töri";
    } else if (RegExp(
            "(angol|nemet|francia|olasz|orosz|spanyol|latin|kinai) nyelv")
        .hasMatch(name)) {
      return (subject?.name ?? subjectName ?? "?").replaceAll(" nyelv", "");
    } else if (RegExp("informatika").hasMatch(name)) {
      return "Infó";
    } else if (RegExp("osztalyfonoki").hasMatch(name)) {
      return "Ofő";
    }

    return subject?.name.capital() ?? subjectName?.capital() ?? "?";
  }
}

// new v5 thingie
class SubjectBooklet {
  static String resolveVariant(
          {GradeSubject? subject,
          String? subjectName,
          required BuildContext context}) =>
      _resolve(subject: subject, subjectName: subjectName);

  static String _resolve({GradeSubject? subject, String? subjectName}) {
    assert(!(subject == null && subjectName == null));

    String name = (subject?.name ?? subjectName ?? "")
        .toLowerCase()
        .specialChars()
        .trim();
    String category =
        subject?.category.description.toLowerCase().specialChars() ?? "";

    String basePath = "assets/svg/cover_arts";

    if (RegExp("mate(k|matika)").hasMatch(name) || category == "matematika") {
      return "$basePath/grid.svg";
    } else if (RegExp("magyar nyelv|nyelvtan").hasMatch(name)) {
      return "$basePath/line.svg";
    } else if (RegExp("irodalom").hasMatch(name)) {
      return "$basePath/line.svg";
    } else if (RegExp("tor(i|tenelem)").hasMatch(name)) {
      return "$basePath/line.svg";
    } else if (RegExp("foldrajz").hasMatch(name)) {
      return "$basePath/plain.svg";
    } else if (RegExp("rajz|muvtori|muveszet|vizualis").hasMatch(name)) {
      return "$basePath/plain.svg";
    } else if (RegExp("fizika").hasMatch(name)) {
      return "$basePath/plain.svg";
    } else if (RegExp("^enek|zene|szolfezs|zongora|korus").hasMatch(name)) {
      return "$basePath/vocal.svg";
    } else if (RegExp("^tes(i|tneveles)|sport|edzeselmelet").hasMatch(name)) {
      return "$basePath/plain.svg";
    } else if (RegExp("kemia").hasMatch(name)) {
      return "$basePath/plain.svg";
    } else if (RegExp("biologia").hasMatch(name)) {
      return "$basePath/plain.svg";
    } else if (RegExp(
            "kornyezet|termeszet ?(tudomany|ismeret)|hon( es nep)?ismeret")
        .hasMatch(name)) {
      return "$basePath/plain.svg";
    } else if (RegExp("(hit|erkolcs)tan|vallas|etika|bibliaismeret")
        .hasMatch(name)) {
      return "$basePath/line.svg";
    } else if (RegExp("penzugy").hasMatch(name)) {
      return "$basePath/plain.svg";
    } else if (RegExp("informatika|szoftver|iroda|digitalis").hasMatch(name)) {
      return "$basePath/grid.svg";
    } else if (RegExp("prog").hasMatch(name)) {
      return "$basePath/grid.svg";
    } else if (RegExp("halozat").hasMatch(name)) {
      return "$basePath/grid.svg";
    } else if (RegExp("szinhaz").hasMatch(name)) {
      return "$basePath/vocal.svg";
    } else if (RegExp("film|media").hasMatch(name)) {
      return "$basePath/plain.svg";
    } else if (RegExp("elektro(tech)?nika").hasMatch(name)) {
      return "$basePath/grid.svg";
    } else if (RegExp("gepesz|mernok|ipar").hasMatch(name)) {
      return "$basePath/grid.svg";
    } else if (RegExp("technika").hasMatch(name)) {
      return "$basePath/plain.svg";
    } else if (RegExp("tanc").hasMatch(name)) {
      return "$basePath/vocal.svg";
    } else if (RegExp("filozofia").hasMatch(name)) {
      return "$basePath/line.svg";
    } else if (RegExp("osztaly(fonoki|kozosseg)|kozossegi|neveles")
            .hasMatch(name) ||
        name == "ofo") {
      return "$basePath/plain.svg";
    } else if (RegExp("gazdasag").hasMatch(name)) {
      return "$basePath/line.svg";
    } else if (RegExp("szorgalom").hasMatch(name)) {
      return "$basePath/plain.svg";
    } else if (RegExp("magatartas").hasMatch(name)) {
      return "$basePath/plain.svg";
    } else if (RegExp(
            "angol|nemet|francia|olasz|orosz|spanyol|latin|kinai|nyelv")
        .hasMatch(name)) {
      return "$basePath/line.svg";
    } else if (RegExp("linux").hasMatch(name)) {
      return "$basePath/plain.svg";
    } else if (RegExp("adatbazis").hasMatch(name)) {
      return "$basePath/grid.svg";
    } else if (RegExp("asztali alkalmazasok").hasMatch(name)) {
      return "$basePath/grid.svg";
    } else if (RegExp("projekt").hasMatch(name)) {
      return "$basePath/plain.svg";
    }

    return "$basePath/plain.svg";
  }
}
