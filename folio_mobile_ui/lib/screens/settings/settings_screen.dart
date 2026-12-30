/*
    Folio, the unofficial client for e-Kréta
    Copyright (C) 2025  Folio team

    This program is free software: you can redistribute it and/or modify
    it under the terms of the GNU Affero General Public License as
    published by the Free Software Foundation, either version 3 of the
    License, or (at your option) any later version.

    This program is distributed in the hope that it will be useful,
    but WITHOUT ANY WARRANTY; without even the implied warranty of
    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
    GNU Affero General Public License for more details.

    You should have received a copy of the GNU Affero General Public License
    along with this program.  If not, see <https://www.gnu.org/licenses/>.
*/

// ignore_for_file: no_leading_underscores_for_local_identifiers, use_build_context_synchronously, deprecated_member_use

import 'dart:io';

import 'package:folio/helpers/notification_helper.dart';
import 'package:folio/api/providers/database_provider.dart';
import 'package:folio/api/providers/wear_provider.dart';
import 'package:i18n_extension/i18n_extension.dart';
import 'package:folio/helpers/quick_actions.dart';
import 'package:folio/helpers/subject.dart';
import 'package:folio/api/providers/liveactivity/platform_channel.dart';
import 'package:folio/helpers/android_live_activity_helper.dart';
import 'package:folio/api/providers/live_card_provider.dart';
import 'package:folio/api/providers/update_provider.dart';
import 'package:folio/models/icon_pack.dart';
import 'package:folio/models/settings.dart';
import 'package:folio/services/home_widget_sync_service.dart';
import 'package:folio/services/ios_liquid_glass_service.dart';
import 'package:folio/services/local_notification_service.dart';
import 'package:folio/services/shizuku_service.dart';
import 'package:folio/theme/colors/colors.dart';
import 'package:folio/theme/observer.dart';
import 'package:folio/utils/format.dart';
import 'package:folio_kreta_api/models/grade.dart';
import 'package:folio_kreta_api/providers/absence_provider.dart';
import 'package:folio_kreta_api/providers/grade_provider.dart';
import 'package:folio_kreta_api/providers/timetable_provider.dart';
import 'package:folio/api/providers/user_provider.dart';
import 'package:folio_mobile_ui/common/action_button.dart';
import 'package:folio_mobile_ui/common/liquid_glass/ios_liquid_glass_widgets.dart';
import 'package:folio_mobile_ui/common/panel/panel_button.dart';
import 'package:folio_mobile_ui/common/splitted_panel/splitted_panel.dart';
import 'package:folio_mobile_ui/common/widgets/grade/surprise_grade.dart';
import 'package:folio_mobile_ui/common/widgets/update/update_viewable.dart';
import 'package:folio_mobile_ui/screens/settings/custom_timetable_editor_screen.dart';
import 'package:folio_mobile_ui/screens/settings/home_widget_customizer_screen.dart';
import 'package:folio_mobile_ui/screens/settings/live_activity_consent_dialog.dart';
import 'package:folio_mobile_ui/screens/settings/navbar_order_screen.dart';
import 'package:folio_mobile_ui/screens/settings/app_icon_screen.dart';
import 'package:folio_mobile_ui/screens/settings/privileged_service_logos.dart';
import 'package:folio_mobile_ui/screens/settings/school_breaks_screen.dart';
import 'package:folio_mobile_ui/screens/settings/settings_helper.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'settings_screen.i18n.dart';
// ignore: unused_import
import 'submenu/submenu_screen.i18n.dart' hide SettingsLocalization;

class _SettingsSection {
  final String category;
  final List<String> searchTerms;
  final List<Widget> items;
  const _SettingsSection({
    required this.category,
    required this.searchTerms,
    required this.items,
  });
}

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  SettingsScreenState createState() => SettingsScreenState();
}

class SettingsScreenState extends State<SettingsScreen>
    with SingleTickerProviderStateMixin {
  int devmodeCountdown = 5;
  Future<Map>? futureRelease;
  String? _lastShownPairingCode;

  late UserProvider user;
  late UpdateProvider updateProvider;
  late SettingsProvider settings;

  late AnimationController _hideContainersController;
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _editSubjectNameCtrl = TextEditingController();
  final TextEditingController _editTeacherNameCtrl = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ScrollController _chipScrollController = ScrollController();
  String _searchQuery = '';
  final ValueNotifier<String?> _activeNavCategoryNotifier =
      ValueNotifier<String?>('general');
  bool _themeColorOpen = false;

  final Map<String, GlobalKey> _sectionKeys = {
    'general': GlobalKey(),
    'appearance': GlobalKey(),
    'grades': GlobalKey(),
    'notifications': GlobalKey(),
    'other': GlobalKey(),
    'about': GlobalKey(),
  };

  final Map<String, GlobalKey> _chipKeys = {
    'general': GlobalKey(),
    'appearance': GlobalKey(),
    'grades': GlobalKey(),
    'notifications': GlobalKey(),
    'other': GlobalKey(),
    'about': GlobalKey(),
  };

  double? _tempRounding;
  double? _tempCountdownMinutes;
  ShizukuStatus _shizukuStatus = const ShizukuStatus();

  late List<Grade> _editedSubjects;

  Future<void> _refreshShizukuStatus({String? backend}) async {
    if (!Platform.isAndroid) return;
    final st = await ShizukuService.getStatus(backend: backend);
    if (mounted) setState(() => _shizukuStatus = st);
  }

  String _sFill(String key, List<Object> params) =>
      SettingsLocalization(SettingsLocalization(key).i18n).fill(params);

  String _privilegedBackendLabel(String backend) {
    switch (backend) {
      case 'porter':
        return 'priv_backend_porter'.i18n;
      case 'dhizuku':
        return 'priv_backend_dhizuku'.i18n;
      case 'shevery':
        return 'priv_backend_shevery'.i18n;
      case 'manual_adb':
        return 'priv_backend_manual'.i18n;
      case 'shizuku':
      default:
        return 'priv_backend_shizuku'.i18n;
    }
  }

  String _privilegedDownloadUrl(String backend) {
    switch (backend) {
      case 'porter':
        return 'https://github.com/d4rken-org/porter/releases/latest';
      case 'dhizuku':
        return 'https://github.com/iamr0s/Dhizuku/releases/latest';
      case 'shevery':
        return 'https://github.com/HmnDev-Tech/shevery/releases/latest';
      case 'shizuku':
      default:
        return 'https://shizuku.rikka.app/';
    }
  }

  Future<void> _enableCustomTimetableWithWarning(
      {bool openEditorAfter = false}) async {
    final provider = Provider.of<SettingsProvider>(context, listen: false);
    final confirmed = await showDialog<bool>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(20.0)),
        title: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: Colors.amber),
            const SizedBox(width: 10.0),
            Expanded(child: Text("custom_tt_warn_title".i18n)),
          ],
        ),
        content: Text("custom_tt_warn_body".i18n),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text("cancel".i18n),
          ),
          FilledButton(
            onPressed: () {
              // Flip ON immediately before closing dialog so UI updates on the exact frame
              provider.update(customTimetableEnabled: true);
              if (mounted) setState(() {});
              Navigator.of(ctx).pop(true);
            },
            child: Text("understand".i18n),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      if (!provider.customTimetableEnabled) {
        await provider.update(customTimetableEnabled: true);
      }
      setState(() {});
      if (openEditorAfter && mounted) {
        await Navigator.of(context, rootNavigator: true).push(
          CupertinoPageRoute(
            builder: (_) => const CustomTimetableEditorScreen(),
          ),
        );
        if (mounted) setState(() {});
      }
    }
  }

  Future<int?> _pickHourDialog(BuildContext context,
      {required String title, required int currentHour}) {
    return showModalBottomSheet<int>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24.0)),
      ),
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        return SafeArea(
          child: SizedBox(
            height: 340.0,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20.0, 16.0, 20.0, 8.0),
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 17.0,
                      fontWeight: FontWeight.w700,
                      color: cs.onSurface,
                    ),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: 24,
                    itemBuilder: (_, h) {
                      final selected = h == currentHour;
                      return ListTile(
                        title: Text(
                          '${h.toString().padLeft(2, '0')}:00',
                          style: TextStyle(
                            fontWeight:
                                selected ? FontWeight.w700 : FontWeight.w500,
                            color: selected ? cs.primary : cs.onSurface,
                          ),
                        ),
                        trailing: selected
                            ? Icon(Icons.check_rounded, color: cs.primary)
                            : null,
                        onTap: () => Navigator.of(ctx).pop(h),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  void initState() {
    super.initState();
    _hideContainersController = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 200));
    _searchController.addListener(() {
      setState(() => _searchQuery = _searchController.text);
    });
    _scrollController.addListener(_updateActiveCategory);
    futureRelease = Provider.of<UpdateProvider>(context, listen: false)
        .installedVersion();
    if (Platform.isAndroid) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _refreshShizukuStatus();
      });
    }
  }

  @override
  void dispose() {
    _hideContainersController.dispose();
    _searchController.dispose();
    _editSubjectNameCtrl.dispose();
    _editTeacherNameCtrl.dispose();
    _scrollController.dispose();
    _chipScrollController.dispose();
    _activeNavCategoryNotifier.dispose();
    super.dispose();
  }

  void _updateActiveCategory() {
    // If scrolled to the very bottom, force the last rendered section active.
    if (_scrollController.hasClients &&
        _scrollController.position.pixels >=
            _scrollController.position.maxScrollExtent - 80) {
      final last = _sectionKeys.keys.lastWhere(
          (k) => _sectionKeys[k]?.currentContext != null,
          orElse: () => 'about');
      if (last != _activeNavCategoryNotifier.value) {
        _haptic();
        _activeNavCategoryNotifier.value = last;
        _scrollChipIntoView(last);
      }
      return;
    }

    String? topmost;
    double topmostY = -double.maxFinite;
    for (final entry in _sectionKeys.entries) {
      final ctx = entry.value.currentContext;
      if (ctx == null) continue;
      final box = ctx.findRenderObject() as RenderBox?;
      if (box == null) continue;
      final dy = box.localToGlobal(Offset.zero).dy;
      if (dy <= 280 && dy > topmostY) {
        topmostY = dy;
        topmost = entry.key;
      }
    }
    if (topmost != null && topmost != _activeNavCategoryNotifier.value) {
      _haptic();
      _activeNavCategoryNotifier.value = topmost;
      _scrollChipIntoView(topmost);
    }
  }

  void _scrollChipIntoView(String catKey) {
    final chipCtx = _chipKeys[catKey]?.currentContext;
    if (chipCtx == null) return;
    Scrollable.ensureVisible(
      chipCtx,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeInOut,
      alignment: 0.5,
    );
  }

  void _scrollToSection(String category) {
    final ctx = _sectionKeys[category]?.currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(
      ctx,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeInOut,
      alignment: 0.0,
    ).then((_) {
      _activeNavCategoryNotifier.value = category;
    });
  }

  // ── Rename helpers ────────────────────────────────────────

  Future<void> _convertProviders() async {
    await Provider.of<GradeProvider>(context, listen: false)
        .convertBySettings();
    await Provider.of<TimetableProvider>(context, listen: false)
        .convertBySettings();
    await Provider.of<AbsenceProvider>(context, listen: false)
        .convertBySettings();
  }

  /// Shows a scrollable list of all subjects. Tapping one opens the rename
  /// dialog for that subject + teacher pair.
  void _showRenamePickerPopup() {
    final gradeProvider = Provider.of<GradeProvider>(context, listen: false);

    final List<Grade> allSubjects = [];
    final seen = <String>{};
    for (final g in gradeProvider.grades) {
      if (seen.contains(g.subject.id)) continue;
      seen.add(g.subject.id);
      allSubjects.add(g);
    }
    allSubjects.sort((a, b) => a.subject.name.compareTo(b.subject.name));

    final settingsProv = Provider.of<SettingsProvider>(context, listen: false);

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(20.0))),
        insetPadding:
            const EdgeInsets.symmetric(horizontal: 24.0, vertical: 40.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20.0, 20.0, 20.0, 8.0),
              child: Row(
                children: [
                  Icon(Icons.school_outlined,
                      size: 20.0,
                      color: AppColors.of(context).text.withValues(alpha: .85)),
                  const SizedBox(width: 10.0),
                  Text(
                    "rename_subjects".i18n,
                    style: TextStyle(
                      fontSize: 17.0,
                      fontWeight: FontWeight.w700,
                      color: AppColors.of(context).text,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 420.0),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: allSubjects.length,
                itemBuilder: (_, i) {
                  final g = allSubjects[i];
                  final subName =
                      g.subject.isRenamed && settingsProv.renamedSubjectsEnabled
                          ? g.subject.renamedTo ?? g.subject.name.capital()
                          : g.subject.name.capital();
                  final teachName =
                      g.teacher.isRenamed && settingsProv.renamedTeachersEnabled
                          ? g.teacher.renamedTo ?? g.teacher.name.capital()
                          : g.teacher.name.capital();
                  final isRenamed = g.subject.isRenamed || g.teacher.isRenamed;
                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 20.0, vertical: 2.0),
                    leading: Icon(
                      SubjectIcon.resolveVariant(
                          context: context, subject: g.subject),
                      size: 22.0,
                      color: isRenamed
                          ? Theme.of(context).colorScheme.secondary
                          : AppColors.of(context).text.withValues(alpha: .75),
                    ),
                    title: Text(
                      subName ?? '',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontStyle:
                            isRenamed && settingsProv.renamedSubjectsItalics
                                ? FontStyle.italic
                                : FontStyle.normal,
                        color:
                            AppColors.of(context).text.withValues(alpha: .95),
                      ),
                    ),
                    subtitle: Text(
                      teachName ?? '',
                      style: TextStyle(
                        fontSize: 13.0,
                        color:
                            AppColors.of(context).text.withValues(alpha: .55),
                      ),
                    ),
                    trailing: isRenamed
                        ? Icon(Icons.edit_rounded,
                            size: 16.0,
                            color: Theme.of(context)
                                .colorScheme
                                .secondary
                                .withValues(alpha: .7))
                        : null,
                    onTap: () {
                      Navigator.of(ctx).pop();
                      _showEditSubjectPopup(g);
                    },
                  );
                },
              ),
            ),
            const SizedBox(height: 8.0),
          ],
        ),
      ),
    );
  }

  /// Shows a dialog to rename the subject + teacher of a given [grade].
  void _showEditSubjectPopup(Grade grade) {
    _editSubjectNameCtrl.text = grade.subject.renamedTo ?? '';
    _editTeacherNameCtrl.text = grade.teacher.renamedTo ?? '';

    final db = Provider.of<DatabaseProvider>(context, listen: false);
    final userProv = Provider.of<UserProvider>(context, listen: false);

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(18.0))),
          contentPadding: const EdgeInsets.fromLTRB(24.0, 12.0, 24.0, 0.0),
          title: Row(
            children: [
              Icon(
                SubjectIcon.resolveVariant(
                    context: context, subject: grade.subject),
                size: 20.0,
                color: AppColors.of(context).text.withValues(alpha: .85),
              ),
              const SizedBox(width: 8.0),
              Expanded(
                child: Text(
                  grade.subject.name.capital() ?? '',
                  style: const TextStyle(fontSize: 17.0),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                onPressed: () async {
                  final subs =
                      await db.userQuery.renamedSubjects(userId: userProv.id!);
                  subs.remove(grade.subject.id);
                  await db.userStore
                      .storeRenamedSubjects(subs, userId: userProv.id!);
                  final teach =
                      await db.userQuery.renamedTeachers(userId: userProv.id!);
                  teach.remove(grade.teacher.id);
                  await db.userStore
                      .storeRenamedTeachers(teach, userId: userProv.id!);
                  await _convertProviders();
                  Navigator.of(ctx).pop();
                  setState(() {});
                },
                icon: Icon(Icons.delete_rounded,
                    size: 18.0,
                    color: AppColors.of(context).text.withValues(alpha: .55)),
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "rename_it".i18n,
                style: TextStyle(
                    fontSize: 12.0,
                    fontWeight: FontWeight.w600,
                    color: AppColors.of(context).text.withValues(alpha: .55)),
              ),
              const SizedBox(height: 6.0),
              TextField(
                controller: _editSubjectNameCtrl,
                decoration: InputDecoration(
                  border: OutlineInputBorder(
                    borderSide:
                        const BorderSide(color: Colors.grey, width: 1.5),
                    borderRadius: BorderRadius.circular(12.0),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderSide:
                        const BorderSide(color: Colors.grey, width: 1.5),
                    borderRadius: BorderRadius.circular(12.0),
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12.0),
                  hintText: "modified_name".i18n,
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.close_rounded,
                        color: Colors.grey, size: 16.0),
                    onPressed: () => setS(() => _editSubjectNameCtrl.text = ''),
                  ),
                ),
              ),
              const SizedBox(height: 14.0),
              Text(
                "rename_te".i18n,
                style: TextStyle(
                    fontSize: 12.0,
                    fontWeight: FontWeight.w600,
                    color: AppColors.of(context).text.withValues(alpha: .55)),
              ),
              const SizedBox(height: 6.0),
              TextField(
                controller: _editTeacherNameCtrl,
                decoration: InputDecoration(
                  border: OutlineInputBorder(
                    borderSide:
                        const BorderSide(color: Colors.grey, width: 1.5),
                    borderRadius: BorderRadius.circular(12.0),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderSide:
                        const BorderSide(color: Colors.grey, width: 1.5),
                    borderRadius: BorderRadius.circular(12.0),
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12.0),
                  hintText: "modified_name".i18n,
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.close_rounded,
                        color: Colors.grey, size: 16.0),
                    onPressed: () => setS(() => _editTeacherNameCtrl.text = ''),
                  ),
                ),
              ),
              const SizedBox(height: 8.0),
            ],
          ),
          actions: [
            TextButton(
              child: Text("cancel".i18n,
                  style: const TextStyle(fontWeight: FontWeight.w500)),
              onPressed: () => Navigator.of(ctx).pop(),
            ),
            TextButton(
              child: Text("done".i18n,
                  style: const TextStyle(fontWeight: FontWeight.w500)),
              onPressed: () async {
                final subs =
                    await db.userQuery.renamedSubjects(userId: userProv.id!);
                subs[grade.subject.id] = _editSubjectNameCtrl.text;
                await db.userStore
                    .storeRenamedSubjects(subs, userId: userProv.id!);
                final teach =
                    await db.userQuery.renamedTeachers(userId: userProv.id!);
                teach[grade.teacher.id ?? ''] = _editTeacherNameCtrl.text;
                await db.userStore
                    .storeRenamedTeachers(teach, userId: userProv.id!);
                await _convertProviders();
                Navigator.of(ctx).pop();
                setState(() {});
              },
            ),
          ],
        ),
      ),
    ).then((_) {
      _editSubjectNameCtrl.text = '';
      _editTeacherNameCtrl.text = '';
    });
  }

  Widget _buildSectionHeader(String catKey, String label) {
    return Padding(
      key: _sectionKeys[catKey],
      padding: const EdgeInsets.only(top: 14.0, bottom: 8.0, left: 28.0),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }

  Widget _subSetting(Widget child) => child;

  void _haptic() {
    switch (settings.vibrate) {
      case VibrationStrength.off:
        break;
      case VibrationStrength.light:
        HapticFeedback.selectionClick();
      case VibrationStrength.medium:
        HapticFeedback.lightImpact();
      case VibrationStrength.strong:
        HapticFeedback.mediumImpact();
    }
  }

  Future<void> _checkFirebaseStatus(BuildContext context) async {
    HapticFeedback.heavyImpact();
    final db = Provider.of<DatabaseProvider>(context, listen: false);
    final currentUser = Provider.of<UserProvider>(context, listen: false).user;
    if (currentUser == null) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        content: Row(
          children: [
            const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
            const SizedBox(width: 16.0),
            Text('firebase_checking'.i18n),
          ],
        ),
      ),
    );

    final status = await NotificationHelper.checkStatus(currentUser, db);

    if (!context.mounted) return;
    Navigator.of(context, rootNavigator: true).pop();

    final (IconData icon, Color color, String message) = switch (status) {
      NotificationRegistrationStatus.registered => (
          Icons.check_circle_rounded,
          Colors.green,
          'firebase_reg_registered'.i18n,
        ),
      NotificationRegistrationStatus.tokenMismatch => (
          Icons.warning_rounded,
          Colors.orange,
          'firebase_reg_token_mismatch'.i18n,
        ),
      NotificationRegistrationStatus.notRegistered => (
          Icons.cancel_rounded,
          Colors.red,
          'firebase_reg_not_registered'.i18n,
        ),
      NotificationRegistrationStatus.noToken => (
          Icons.warning_rounded,
          Colors.orange,
          'firebase_reg_no_token'.i18n,
        ),
    };

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(icon, color: color, size: 36.0),
        title: Text('firebase_reg_title'.i18n),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('done'.i18n),
          ),
        ],
      ),
    );
  }

  Widget _buildSliderCard({
    required IconData icon,
    required String label,
    required String valueText,
    required double value,
    required double min,
    required double max,
    int? divisions,
    required void Function(double) onChanged,
    void Function(double)? onChangeEnd,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final textColor = AppColors.of(context).text;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14.0, 12.0, 14.0, 4.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(children: [
            Icon(icon, size: 22.0, color: textColor.withValues(alpha: 0.85)),
            const SizedBox(width: 16.0),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w600,
                  color: textColor.withValues(alpha: 0.95),
                ),
              ),
            ),
            const SizedBox(width: 8.0),
            Text(
              valueText,
              style: TextStyle(
                fontSize: 14.0,
                fontWeight: FontWeight.w600,
                color: textColor.withValues(alpha: 0.7),
              ),
            ),
          ]),
          AdaptiveLiquidGlassSlider(
            value: value,
            min: min,
            max: max,
            divisions: divisions,
            activeColor: colorScheme.secondary,
            onChanged: onChanged,
            onChangeEnd: onChangeEnd,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    user = Provider.of<UserProvider>(context);
    settings = Provider.of<SettingsProvider>(context);
    updateProvider = Provider.of<UpdateProvider>(context);

    if (settings.developerMode) devmodeCountdown = -1;

    final gradeProvider = Provider.of<GradeProvider>(context);
    _editedSubjects = gradeProvider.grades
        .where((e) => e.teacher.isRenamed || e.subject.isRenamed)
        .toSet()
        .toList()
      ..sort((a, b) => a.subject.name.compareTo(b.subject.name));

    final allSections = _buildAllSections(context);

    final bool isSearching = _searchQuery.isNotEmpty;

    final Map<String, List<Widget>> grouped = {
      'general': [],
      'appearance': [],
      'grades': [],
      'notifications': [],
      'other': [],
      'about': [],
    };
    final List<Widget> searchResults = [];

    for (final s in allSections) {
      if (isSearching) {
        if (s.searchTerms
            .any((t) => t.toLowerCase().contains(_searchQuery.toLowerCase()))) {
          searchResults.addAll(s.items);
        }
      } else {
        grouped[s.category]?.addAll(s.items);
      }
    }

    final navCategories = <Map<String, dynamic>>[
      {
        'key': 'general',
        'label': 'general'.i18n,
        'icon': Icons.settings_rounded
      },
      {
        'key': 'appearance',
        'label': 'personalization'.i18n,
        'icon': Icons.visibility_rounded
      },
      {
        'key': 'grades',
        'label': 'grades'.i18n,
        'icon': Icons.bar_chart_rounded
      },
      {
        'key': 'notifications',
        'label': 'notifications_section'.i18n,
        'icon': Icons.notifications_outlined
      },
      {'key': 'other', 'label': 'other'.i18n, 'icon': Icons.more_horiz_rounded},
      {
        'key': 'about',
        'label': 'about'.i18n,
        'icon': Icons.info_outline_rounded
      },
    ];

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Header (Clean Material You) ───────────────────────────
          Container(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primaryContainer,
              borderRadius:
                  const BorderRadius.vertical(bottom: Radius.circular(28.0)),
            ),
            child: SafeArea(
              bottom: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Back button + title row
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20.0, 12.0, 20.0, 0.0),
                    child: Row(
                      children: [
                        if (settings.iosLiquidGlass)
                          IosLiquidGlassButton(
                            sfSymbol: 'chevron.left',
                            isCircle: true,
                            height: 40.0,
                            iconSize: 15.5,
                            foregroundColor: Theme.of(context)
                                .colorScheme
                                .onPrimaryContainer,
                            onTap: () => Navigator.of(context).maybePop(),
                          )
                        else
                          GestureDetector(
                            onTap: () => Navigator.of(context).maybePop(),
                            child: Container(
                              width: 40.0,
                              height: 40.0,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onPrimaryContainer
                                    .withValues(alpha: 0.12),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.arrow_back_ios_new_rounded,
                                size: 18.0,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onPrimaryContainer,
                              ),
                            ),
                          ),
                        const SizedBox(width: 12.0),
                        Expanded(
                          child: Text(
                            "settings".i18n,
                            style: TextStyle(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onPrimaryContainer,
                              fontSize: 28.0,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.4,
                            ),
                          ),
                        ),
                        if (isSearching)
                          settings.iosLiquidGlass
                              ? IosLiquidGlassButton(
                                  sfSymbol: 'xmark',
                                  isCircle: true,
                                  height: 40.0,
                                  iconSize: 15.0,
                                  foregroundColor: Theme.of(context)
                                      .colorScheme
                                      .onPrimaryContainer,
                                  onTap: () {
                                    _searchController.clear();
                                    setState(() => _searchQuery = '');
                                  },
                                )
                              : GestureDetector(
                                  onTap: () {
                                    _searchController.clear();
                                    setState(() => _searchQuery = '');
                                  },
                                  child: Container(
                                    width: 40.0,
                                    height: 40.0,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onPrimaryContainer
                                          .withValues(alpha: 0.12),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      Icons.close_rounded,
                                      size: 18.0,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onPrimaryContainer,
                                    ),
                                  ),
                                ),
                      ],
                    ),
                  ),

                  // Search bar (Simple Material You Pill)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16.0, 12.0, 16.0, 8.0),
                    child: TextField(
                      controller: _searchController,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onPrimaryContainer,
                        fontWeight: FontWeight.w500,
                      ),
                      decoration: InputDecoration(
                        hintText: "search".i18n,
                        hintStyle: TextStyle(
                          color: Theme.of(context)
                              .colorScheme
                              .onPrimaryContainer
                              .withValues(alpha: 0.5),
                          fontWeight: FontWeight.w400,
                        ),
                        prefixIcon: Icon(
                          Icons.search_rounded,
                          size: 20.0,
                          color: Theme.of(context)
                              .colorScheme
                              .onPrimaryContainer
                              .withValues(alpha: 0.55),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 18.0, vertical: 12.0),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24.0),
                          borderSide: BorderSide.none,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24.0),
                          borderSide: BorderSide.none,
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24.0),
                          borderSide: BorderSide.none,
                        ),
                        filled: true,
                        fillColor: Theme.of(context)
                            .colorScheme
                            .onPrimaryContainer
                            .withValues(alpha: 0.10),
                      ),
                    ),
                  ),

                  // ── Category chips (Clean Material You) ──
                  if (!isSearching)
                    ValueListenableBuilder<String?>(
                      valueListenable: _activeNavCategoryNotifier,
                      builder: (context, activeCategory, _) =>
                          SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        controller: _chipScrollController,
                        padding:
                            const EdgeInsets.fromLTRB(14.0, 4.0, 14.0, 14.0),
                        child: Row(
                          children: navCategories.map((c) {
                            final catKey = c['key'] as String;
                            final isActive = activeCategory == catKey;
                            final colorScheme = Theme.of(context).colorScheme;
                            return Padding(
                              key: _chipKeys[catKey],
                              padding: const EdgeInsets.only(right: 4.0),
                              child: GestureDetector(
                                onTap: () => _scrollToSection(catKey),
                                child: settings.iosLiquidGlass && isActive
                                    ? IosLiquidGlassContainer(
                                        cornerRadius: 20.0,
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 14.0, vertical: 8.0),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              c['icon'] as IconData,
                                              size: 15.5,
                                              color: colorScheme.primary,
                                            ),
                                            const SizedBox(width: 6.0),
                                            Text(
                                              c['label'] as String,
                                              style: TextStyle(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w700,
                                                color: colorScheme.primary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      )
                                    : AnimatedContainer(
                                        duration:
                                            const Duration(milliseconds: 200),
                                        curve: Curves.easeOutCubic,
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 14.0, vertical: 8.0),
                                        decoration: BoxDecoration(
                                          color: isActive
                                              ? colorScheme.secondary
                                                  .withValues(alpha: 0.16)
                                              : Colors.transparent,
                                          borderRadius:
                                              BorderRadius.circular(20.0),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              c['icon'] as IconData,
                                              size: 15.5,
                                              color: isActive
                                                  ? colorScheme.secondary
                                                  : colorScheme
                                                      .onPrimaryContainer
                                                      .withValues(alpha: 0.65),
                                            ),
                                            const SizedBox(width: 6.0),
                                            Text(
                                              c['label'] as String,
                                              style: TextStyle(
                                                fontSize: 13.5,
                                                fontWeight: isActive
                                                    ? FontWeight.w700
                                                    : FontWeight.w500,
                                                color: isActive
                                                    ? colorScheme.secondary
                                                    : colorScheme
                                                        .onPrimaryContainer
                                                        .withValues(
                                                            alpha: 0.65),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),

          // ── Scrollable content ────────────────────────────────
          Expanded(
            child: AnimatedBuilder(
              animation: _hideContainersController,
              builder: (context, scrollBody) {
                final double op =
                    (1.0 - _hideContainersController.value).clamp(0.0, 1.0);
                if (op >= 0.999) return scrollBody!;
                return Opacity(opacity: op, child: scrollBody);
              },
              child: SingleChildScrollView(
                  controller: _scrollController,
                  physics: const BouncingScrollPhysics(
                      parent: AlwaysScrollableScrollPhysics()),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 2.0),

                        // Update banner (always at top)
                        if (!isSearching && updateProvider.available)
                          UpdateViewable(updateProvider.releases.first),

                        // Content
                        if (isSearching) ...[
                          const SizedBox(height: 12.0),
                          if (searchResults.isEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 32.0),
                              child: Center(
                                child: Text(
                                  '🔍',
                                  style: TextStyle(
                                    fontSize: 36.0,
                                    color: AppColors.of(context)
                                        .text
                                        .withValues(alpha: 0.25),
                                  ),
                                ),
                              ),
                            )
                          else
                            SplittedPanel(
                              padding: const EdgeInsets.only(
                                  bottom: 16.0, left: 20.0, right: 20.0),
                              cardPadding: const EdgeInsets.all(4.0),
                              spacing: 4.0,
                              isSeparated: false,
                              children: searchResults,
                            ),
                        ] else ...[
                          for (final entry in [
                            ('general', 'general'.i18n),
                            ('appearance', 'personalization'.i18n),
                            ('grades', 'grades'.i18n),
                            ('notifications', 'notifications_section'.i18n),
                            ('other', 'other'.i18n),
                            ('about', 'about'.i18n),
                          ])
                            if (grouped[entry.$1]!.isNotEmpty) ...[
                              _buildSectionHeader(entry.$1, entry.$2),
                              SplittedPanel(
                                padding: const EdgeInsets.only(
                                    bottom: 16.0, left: 20.0, right: 20.0),
                                cardPadding: const EdgeInsets.all(4.0),
                                spacing: 4.0,
                                isSeparated: false,
                                children: grouped[entry.$1]!,
                              ),
                            ],
                        ],

                        const SizedBox(height: 20.0),

                        // Version info
                        SafeArea(
                          top: false,
                          child: Center(
                            child: GestureDetector(
                              onTap: () {
                                if (devmodeCountdown > 0) {
                                  ScaffoldMessenger.of(context)
                                      .showSnackBar(SnackBar(
                                    duration: const Duration(milliseconds: 200),
                                    content: Text("devmoretaps"
                                        .i18n
                                        .replaceFirst(
                                            '%s', '$devmodeCountdown')),
                                  ));
                                  setState(() => devmodeCountdown--);
                                } else if (devmodeCountdown == 0) {
                                  ScaffoldMessenger.of(context)
                                      .showSnackBar(SnackBar(
                                    content: Text("devactivated".i18n),
                                  ));
                                  settings.update(developerMode: true);
                                  setState(() => devmodeCountdown--);
                                }
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 18.0, vertical: 8.0),
                                decoration: BoxDecoration(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .secondaryContainer
                                      .withValues(alpha: 0.7),
                                  borderRadius: BorderRadius.circular(24.0),
                                ),
                                child: Text(
                                  "Pergamen v1.2.32",
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall!
                                      .copyWith(
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.4,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onSecondaryContainer,
                                      ),
                                ),
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 20.0),

                        // Developer settings (shown below version after unlocking)
                        if (settings.developerMode) ...[
                          const SizedBox(height: 20.0),
                        ],
                      ],
                    ),
                  ),
                ),
            ),
          ),
        ],
      ),
    );
  }

  List<_SettingsSection> _buildAllSections(BuildContext context) {
    final textColor = AppColors.of(context).text;
    final titleColor = textColor.withValues(alpha: 0.95);
    final iconColor = textColor.withValues(alpha: 0.85);
    final valueColor = textColor.withValues(alpha: 0.70);
    final chevronColor = textColor.withValues(alpha: 0.55);

    return [
      // ── GENERAL ──────────────────────────────────────────────

      // Bell delay + Show breaks
      _SettingsSection(
        category: 'general',
        searchTerms: [
          'csengő',
          'késés',
          'bell',
          'delay',
          'harang',
          'szünet',
          'breaks',
          'szünetek'
        ],
        items: [
          PanelButton(
            padding: const EdgeInsets.only(left: 14.0, right: 6.0),
            onPressed: () {
              SettingsHelper.bellDelay(context);
              setState(() {});
            },
            title: Text("bell_delay".i18n, style: TextStyle(color: titleColor)),
            leading: Icon(
              settings.bellDelayEnabled
                  ? Icons.notifications_outlined
                  : Icons.notifications_off_rounded,
              size: 22.0,
              color: iconColor,
            ),
            trailingDivider: true,
            trailing: AdaptiveLiquidGlassSwitch(
              onChanged: (v) {
                _haptic();
                settings.update(bellDelayEnabled: v);
              },
              value: settings.bellDelayEnabled,
            ),
          ),
          PanelButton(
            padding: const EdgeInsets.only(left: 14.0, right: 6.0),
            onPressed: () {
              settings.update(showBreaks: !settings.showBreaks);
              setState(() {});
            },
            title:
                Text("show_breaks".i18n, style: TextStyle(color: titleColor)),
            leading: Icon(
              settings.showBreaks
                  ? Icons.visibility_rounded
                  : Icons.visibility_off_rounded,
              size: 22.0,
              color: iconColor,
            ),
            trailing: AdaptiveLiquidGlassSwitch(
              onChanged: (v) {
                _haptic();
                settings.update(showBreaks: v);
              },
              value: settings.showBreaks,
            ),
          ),
          // BETA Manual Custom Timetable
          Consumer<SettingsProvider>(
            builder: (context, liveSettings, _) => PanelButton(
              padding: const EdgeInsets.only(left: 14.0, right: 6.0),
              trailingDivider: true,
              onPressed: () async {
                _haptic();
                if (liveSettings.customTimetableEnabled) {
                  await Navigator.of(context, rootNavigator: true).push(
                    CupertinoPageRoute(
                      builder: (_) => const CustomTimetableEditorScreen(),
                    ),
                  );
                  if (mounted) setState(() {});
                } else {
                  await _enableCustomTimetableWithWarning(openEditorAfter: true);
                }
              },
              leading: Icon(Icons.edit_calendar_rounded,
                  size: 22.0, color: iconColor),
              title: Row(
                children: [
                  Flexible(
                    child: Text(
                      "custom_tt_title".i18n,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: titleColor),
                    ),
                  ),
                  const SizedBox(width: 8.0),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 7.0, vertical: 2.0),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.tertiaryContainer,
                      borderRadius: BorderRadius.circular(7.0),
                    ),
                    child: Text(
                      "BETA",
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color:
                            Theme.of(context).colorScheme.onTertiaryContainer,
                      ),
                    ),
                  ),
                ],
              ),
              trailing: AdaptiveLiquidGlassSwitch(
                onChanged: (v) async {
                  _haptic();
                  if (v) {
                    await _enableCustomTimetableWithWarning(
                        openEditorAfter: false);
                  } else {
                    await liveSettings.update(customTimetableEnabled: false);
                    if (mounted) setState(() {});
                  }
                },
                value: liveSettings.customTimetableEnabled,
              ),
            ),
          ),
          // School Breaks & Holidays (Szünetek és szünnapok)
          PanelButton(
            onPressed: () {
              _haptic();
              Navigator.of(context, rootNavigator: true).push(
                MaterialPageRoute(builder: (_) => const SchoolBreaksScreen()),
              );
            },
            leading:
                Icon(Icons.beach_access_rounded, size: 22.0, color: iconColor),
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  "school_breaks_title".i18n,
                  style: TextStyle(color: titleColor),
                ),
                Text(
                  settings.schoolBreaks.items.isEmpty
                      ? "school_breaks_sub_empty".i18n
                      : _sFill("school_breaks_sub_count",
                          [settings.schoolBreaks.items.length.toString()]),
                  style: TextStyle(
                    fontSize: 11.8,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            trailing: Icon(Icons.keyboard_arrow_right_rounded,
                size: 20.0, color: chevronColor),
          ),
        ],
      ),

      // Live activity (iOS only)
      if (Platform.isIOS)
        _SettingsSection(
          category: 'general',
          searchTerms: ['live activity', 'élő tevékenység', 'dinamikus'],
          items: [
            PanelButton(
              padding: const EdgeInsets.only(left: 14.0, right: 6.0),
              onPressed: () {
                if (!settings.liveActivityEnabled &&
                    !settings.liveActivityConsentAccepted) {
                  LiveActivityConsentDialog.show(context)
                      .then((_) => setState(() {}));
                  return;
                }
                final newVal = !settings.liveActivityEnabled;
                settings.update(liveActivityEnabled: newVal);
                if (!newVal) {
                  PlatformChannel.endLiveActivity();
                  LiveCardProvider.serverSync.unregister();
                  LiveCardProvider.hasActivityStarted = false;
                }
                setState(() {});
              },
              title: Text("live_activity_enabled".i18n,
                  style: TextStyle(color: titleColor)),
              leading:
                  Icon(Icons.show_chart_rounded, size: 22.0, color: iconColor),
              trailing: AdaptiveLiquidGlassSwitch(
                onChanged: (v) {
                  if (v && !settings.liveActivityConsentAccepted) {
                    LiveActivityConsentDialog.show(context)
                        .then((_) => setState(() {}));
                    return;
                  }
                  _haptic();
                  settings.update(liveActivityEnabled: v);
                  if (!v) {
                    PlatformChannel.endLiveActivity();
                    LiveCardProvider.serverSync.unregister();
                    LiveCardProvider.hasActivityStarted = false;
                  }
                  setState(() {});
                },
                value: settings.liveActivityEnabled,
              ),
            ),
          ],
        ),

      // Push Notifications: master toggle + per-category
      _SettingsSection(
        category: 'notifications',
        searchTerms: [
          'push értesítés',
          'értesítések',
          'push notification',
          'notifications',
          'jegy értesítés',
          'hiányzás értesítés',
          'üzenet értesítés',
          'óra értesítés',
          'firebase',
        ],
        items: [
          // Master on/off toggle (long press → Firebase registration check)
          PanelButton(
            padding: const EdgeInsets.only(left: 14.0, right: 6.0),
            onPressed: () async {
              _haptic();
              final next = !settings.notificationsEnabled;
              settings.update(notificationsEnabled: next);
              if (next) {
                await LocalNotificationService.requestPermission();
                final u = Provider.of<UserProvider>(context, listen: false).user;
                final db = Provider.of<DatabaseProvider>(context, listen: false);
                if (u != null) {
                  NotificationHelper.initialize(u, db);
                }
              }
              setState(() {});
            },
            onLongPress: () => _checkFirebaseStatus(context),
            title: Text(
              'push_notifications'.i18n,
              style: TextStyle(color: titleColor),
            ),
            leading: Icon(
              settings.notificationsEnabled
                  ? Icons.notifications_rounded
                  : Icons.notifications_off_rounded,
              size: 22.0,
              color: iconColor,
            ),
            trailing: AdaptiveLiquidGlassSwitch(
              onChanged: (v) async {
                _haptic();
                settings.update(notificationsEnabled: v);
                if (v) {
                  await LocalNotificationService.requestPermission();
                  final u =
                      Provider.of<UserProvider>(context, listen: false).user;
                  final db =
                      Provider.of<DatabaseProvider>(context, listen: false);
                  if (u != null) {
                    NotificationHelper.initialize(u, db);
                  }
                }
                setState(() {});
              },
              value: settings.notificationsEnabled,
            ),
          ),
          if (settings.notificationsEnabled) ...[
            // Grades
            _subSetting(PanelButton(
              padding: const EdgeInsets.only(left: 14.0, right: 6.0),
              onPressed: () {
                _haptic();
                settings.update(
                    notificationsGradesEnabled:
                        !settings.notificationsGradesEnabled);
                setState(() {});
              },
              title: Text(
                'notification_grades'.i18n,
                style: TextStyle(color: titleColor),
              ),
              leading: Icon(
                Icons.bookmark_rounded,
                size: 22.0,
                color: iconColor,
              ),
              trailing: AdaptiveLiquidGlassSwitch(
                onChanged: (v) {
                  _haptic();
                  settings.update(notificationsGradesEnabled: v);
                  setState(() {});
                },
                value: settings.notificationsGradesEnabled,
              ),
            )),
            // Absences
            _subSetting(PanelButton(
              padding: const EdgeInsets.only(left: 14.0, right: 6.0),
              onPressed: () {
                _haptic();
                settings.update(
                    notificationsAbsencesEnabled:
                        !settings.notificationsAbsencesEnabled);
                setState(() {});
              },
              title: Text(
                'notification_absences'.i18n,
                style: TextStyle(color: titleColor),
              ),
              leading: Icon(
                Icons.access_time_rounded,
                size: 22.0,
                color: iconColor,
              ),
              trailing: AdaptiveLiquidGlassSwitch(
                onChanged: (v) {
                  _haptic();
                  settings.update(notificationsAbsencesEnabled: v);
                  setState(() {});
                },
                value: settings.notificationsAbsencesEnabled,
              ),
            )),
            // Messages
            _subSetting(PanelButton(
              padding: const EdgeInsets.only(left: 14.0, right: 6.0),
              onPressed: () {
                _haptic();
                settings.update(
                    notificationsMessagesEnabled:
                        !settings.notificationsMessagesEnabled);
                setState(() {});
              },
              title: Text(
                'notification_messages'.i18n,
                style: TextStyle(color: titleColor),
              ),
              leading: Icon(
                Icons.chat_bubble_outline_rounded,
                size: 22.0,
                color: iconColor,
              ),
              trailing: AdaptiveLiquidGlassSwitch(
                onChanged: (v) {
                  _haptic();
                  settings.update(notificationsMessagesEnabled: v);
                  setState(() {});
                },
                value: settings.notificationsMessagesEnabled,
              ),
            )),
            // Lessons
            _subSetting(PanelButton(
              padding: const EdgeInsets.only(left: 14.0, right: 6.0),
              onPressed: () {
                _haptic();
                settings.update(
                    notificationsLessonsEnabled:
                        !settings.notificationsLessonsEnabled);
                setState(() {});
              },
              title: Text(
                'notification_lessons'.i18n,
                style: TextStyle(color: titleColor),
              ),
              leading: Icon(
                Icons.school_rounded,
                size: 22.0,
                color: iconColor,
              ),
              trailing: AdaptiveLiquidGlassSwitch(
                onChanged: (v) {
                  _haptic();
                  settings.update(notificationsLessonsEnabled: v);
                  setState(() {});
                },
                value: settings.notificationsLessonsEnabled,
              ),
            )),
            // Test notification button
            _subSetting(PanelButton(
              onPressed: () async {
                _haptic();
                await LocalNotificationService.sendTestNotification();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      behavior: SnackBarBehavior.floating,
                      content: Text('test_notification_sent'.i18n),
                      duration: const Duration(seconds: 2),
                    ),
                  );
                }
              },
              leading: Icon(Icons.notifications_active_rounded,
                  size: 22.0, color: iconColor),
              title: Text(
                'test_notification'.i18n,
                style: TextStyle(color: titleColor),
              ),
              trailing: Icon(Icons.send_rounded, size: 18.0, color: chevronColor),
            )),
          ],
        ],
      ),

      // Android Live Activity
      if (Platform.isAndroid)
        _SettingsSection(
          category: 'notifications',
          searchTerms: [
            'android',
            'live activity',
            'értesítés',
            'élő',
            'hyper',
            'hyperos',
            'notifikáció',
            'óra értesítés'
          ],
          items: [
            PanelButton(
              padding: const EdgeInsets.only(left: 14.0, right: 6.0),
              onPressed: () {
                final newVal = !settings.androidLiveActivityEnabled;
                settings.update(androidLiveActivityEnabled: newVal);
                if (!newVal) AndroidLiveActivityHelper.cancel();
                setState(() {});
              },
              title: Text(
                "android_live_activity".i18n,
                style: TextStyle(color: titleColor),
              ),
              leading: Icon(
                Icons.show_chart_rounded,
                size: 22.0,
                color: iconColor,
              ),
              trailing: AdaptiveLiquidGlassSwitch(
                onChanged: (v) {
                  _haptic();
                  settings.update(androidLiveActivityEnabled: v);
                  if (!v) AndroidLiveActivityHelper.cancel();
                  setState(() {});
                },
                value: settings.androidLiveActivityEnabled,
              ),
            ),
            if (settings.androidLiveActivityEnabled)
              _subSetting(PanelButton(
                leading: Icon(Icons.smartphone_rounded,
                    size: 22.0, color: iconColor),
                title: Text('android_notification_type'.i18n,
                    style: TextStyle(color: titleColor)),
                trailing: DropdownButtonHideUnderline(
                  child: AdaptiveLiquidGlassDropdown<String>(
                    value: settings.androidLiveNotificationType,
                    isDense: true,
                    borderRadius: BorderRadius.circular(16.0),
                    dropdownColor: Theme.of(context).colorScheme.surface,
                    icon: Padding(
                      padding: const EdgeInsets.only(left: 4.0),
                      child: Icon(Icons.unfold_more_rounded,
                          size: 18.0, color: chevronColor),
                    ),
                    style: TextStyle(
                      fontSize: 14.0,
                      fontWeight: FontWeight.w600,
                      color: valueColor,
                    ),
                    items: [
                      DropdownMenuItem(
                        value: 'native',
                        child: Text('native_android'.i18n),
                      ),
                      const DropdownMenuItem(
                        value: 'hyper_os',
                        child: Text('HyperOS'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v == null) return;
                      _haptic();
                      settings.update(androidLiveNotificationType: v);
                      setState(() {});
                    },
                  ),
                ),
              )),
          ],
        ),

      // Countdown settings (only when Android live activity is enabled, or on iOS)
      if (!Platform.isAndroid || settings.androidLiveActivityEnabled)
        _SettingsSection(
          category: 'notifications',
          searchTerms: [
            'visszaszámlálás',
            'countdown',
            'értesítés',
            'tanóra',
            'szünet',
            'perccel',
            'előtte',
          ],
          items: [
            // Main toggle
            PanelButton(
              padding: const EdgeInsets.only(left: 14.0, right: 6.0),
              onPressed: () {
                _haptic();
                settings.update(
                    liveCountdownEnabled: !settings.liveCountdownEnabled);
                setState(() {});
              },
              title: Text('countdown_enabled'.i18n,
                  style: TextStyle(color: titleColor)),
              leading: Icon(Icons.timer_outlined, size: 22.0, color: iconColor),
              trailing: AdaptiveLiquidGlassSwitch(
                onChanged: (v) {
                  _haptic();
                  settings.update(liveCountdownEnabled: v);
                  setState(() {});
                },
                value: settings.liveCountdownEnabled,
              ),
            ),
            if (settings.liveCountdownEnabled) ...[
              // Before lesson toggle
              _subSetting(PanelButton(
                padding: const EdgeInsets.only(left: 14.0, right: 6.0),
                onPressed: () {
                  _haptic();
                  settings.update(
                      liveCountdownBeforeLesson:
                          !settings.liveCountdownBeforeLesson);
                  setState(() {});
                },
                title: Text('countdown_before_lesson'.i18n,
                    style: TextStyle(color: titleColor)),
                leading:
                    Icon(Icons.schedule_rounded, size: 22.0, color: iconColor),
                trailing: AdaptiveLiquidGlassSwitch(
                  onChanged: (v) {
                    _haptic();
                    settings.update(liveCountdownBeforeLesson: v);
                    setState(() {});
                  },
                  value: settings.liveCountdownBeforeLesson,
                ),
              )),
              // Minutes before (shown when before-lesson is enabled)
              if (settings.liveCountdownBeforeLesson)
                _subSetting(_buildSliderCard(
                  icon: Icons.access_time_rounded,
                  label: 'countdown_before_minutes'.i18n,
                  valueText: 'min_before'.i18n.replaceFirst(
                        '%s',
                        '${(_tempCountdownMinutes?.toInt() ?? settings.liveCountdownBeforeMinutes)}',
                      ),
                  value: _tempCountdownMinutes ??
                      settings.liveCountdownBeforeMinutes.toDouble(),
                  min: 1,
                  max: 90,
                  divisions: 89,
                  onChanged: (v) => setState(() => _tempCountdownMinutes = v),
                  onChangeEnd: (v) {
                    _haptic();
                    settings.update(liveCountdownBeforeMinutes: v.toInt());
                    setState(() => _tempCountdownMinutes = null);
                  },
                )),
              // During lesson toggle
              _subSetting(PanelButton(
                padding: const EdgeInsets.only(left: 14.0, right: 6.0),
                onPressed: () {
                  _haptic();
                  settings.update(
                      liveCountdownDuringLesson:
                          !settings.liveCountdownDuringLesson);
                  setState(() {});
                },
                title: Text('countdown_during_lesson'.i18n,
                    style: TextStyle(color: titleColor)),
                leading:
                    Icon(Icons.menu_book_rounded, size: 22.0, color: iconColor),
                trailing: AdaptiveLiquidGlassSwitch(
                  onChanged: (v) {
                    _haptic();
                    settings.update(liveCountdownDuringLesson: v);
                    setState(() {});
                  },
                  value: settings.liveCountdownDuringLesson,
                ),
              )),
              // During break toggle
              _subSetting(PanelButton(
                padding: const EdgeInsets.only(left: 14.0, right: 6.0),
                onPressed: () {
                  _haptic();
                  settings.update(
                      liveCountdownDuringBreak:
                          !settings.liveCountdownDuringBreak);
                  setState(() {});
                },
                title: Text('countdown_during_break'.i18n,
                    style: TextStyle(color: titleColor)),
                leading: Icon(Icons.free_breakfast_outlined,
                    size: 22.0, color: iconColor),
                trailing: AdaptiveLiquidGlassSwitch(
                  onChanged: (v) {
                    _haptic();
                    settings.update(liveCountdownDuringBreak: v);
                    setState(() {});
                  },
                  value: settings.liveCountdownDuringBreak,
                ),
              )),
            ],
          ],
        ),

      // Start page (dropdown)
      _SettingsSection(
        category: 'general',
        searchTerms: ['kezdőlap', 'start page', 'kezdőoldal'],
        items: [
          PanelButton(
            leading:
                Icon(Icons.play_arrow_rounded, size: 22.0, color: iconColor),
            title: Text('startpage'.i18n, style: TextStyle(color: titleColor)),
            trailing: DropdownButtonHideUnderline(
              child: AdaptiveLiquidGlassDropdown<Pages>(
                value: settings.startPage,
                isDense: true,
                borderRadius: BorderRadius.circular(16.0),
                dropdownColor: Theme.of(context).colorScheme.surface,
                icon: Padding(
                  padding: const EdgeInsets.only(left: 4.0),
                  child: Icon(Icons.unfold_more_rounded,
                      size: 18.0, color: chevronColor),
                ),
                style: TextStyle(
                  fontSize: 14.0,
                  fontWeight: FontWeight.w600,
                  color: valueColor,
                ),
                items: const [Pages.home, Pages.grades, Pages.timetable]
                    .map((p) => DropdownMenuItem<Pages>(
                          value: p,
                          child: Text(SettingsHelper.localizedPageTitles()[p]!
                              .capital()),
                        ))
                    .toList(),
                onChanged: (v) {
                  if (v == null) return;
                  _haptic();
                  settings.update(startPage: v);
                  setState(() {});
                },
              ),
            ),
          ),
        ],
      ),

      // Language (dropdown)
      _SettingsSection(
        category: 'general',
        searchTerms: ['nyelv', 'language', 'Hungarian', 'English'],
        items: [
          PanelButton(
            leading: Icon(Icons.language_rounded, size: 22.0, color: iconColor),
            title: Text('language'.i18n, style: TextStyle(color: titleColor)),
            trailing: DropdownButtonHideUnderline(
              child: AdaptiveLiquidGlassDropdown<String>(
                value: settings.language,
                isDense: true,
                borderRadius: BorderRadius.circular(16.0),
                dropdownColor: Theme.of(context).colorScheme.surface,
                icon: Padding(
                  padding: const EdgeInsets.only(left: 4.0),
                  child: Icon(Icons.unfold_more_rounded,
                      size: 18.0, color: chevronColor),
                ),
                style: TextStyle(
                  fontSize: 14.0,
                  fontWeight: FontWeight.w600,
                  color: valueColor,
                ),
                items: SettingsHelper.langMap.entries
                    .map((e) => DropdownMenuItem<String>(
                          value: e.key,
                          child: Text(e.value.trim()),
                        ))
                    .toList(),
                onChanged: (v) {
                  if (v == null) return;
                  _haptic();
                  Provider.of<SettingsProvider>(context, listen: false)
                      .update(language: v);
                  I18n.of(context).locale = Locale(v, v.toUpperCase());
                  if (Platform.isAndroid || Platform.isIOS) {
                    setupQuickActions();
                  }
                  setState(() {});
                },
              ),
            ),
          ),
        ],
      ),

      // Vibration (dropdown)
      _SettingsSection(
        category: 'general',
        searchTerms: ['rezgés', 'vibrate', 'vibráció'],
        items: [
          PanelButton(
            leading:
                Icon(Icons.vibration_rounded, size: 22.0, color: iconColor),
            title: Text('vibrate'.i18n, style: TextStyle(color: titleColor)),
            trailing: DropdownButtonHideUnderline(
              child: AdaptiveLiquidGlassDropdown<VibrationStrength>(
                value: settings.vibrate,
                isDense: true,
                borderRadius: BorderRadius.circular(16.0),
                dropdownColor: Theme.of(context).colorScheme.surface,
                icon: Padding(
                  padding: const EdgeInsets.only(left: 4.0),
                  child: Icon(Icons.unfold_more_rounded,
                      size: 18.0, color: chevronColor),
                ),
                style: TextStyle(
                  fontSize: 14.0,
                  fontWeight: FontWeight.w600,
                  color: valueColor,
                ),
                items: [
                  VibrationStrength.off,
                  VibrationStrength.light,
                  VibrationStrength.medium,
                  VibrationStrength.strong,
                ]
                    .map((v) => DropdownMenuItem<VibrationStrength>(
                          value: v,
                          child: Text(
                              SettingsHelper.localizedVibrationTitles()[v] ??
                                  ''),
                        ))
                    .toList(),
                onChanged: (v) {
                  if (v == null) return;
                  settings.update(vibrate: v);
                  switch (v) {
                    case VibrationStrength.off:
                      break;
                    case VibrationStrength.light:
                      HapticFeedback.selectionClick();
                    case VibrationStrength.medium:
                      HapticFeedback.lightImpact();
                    case VibrationStrength.strong:
                      HapticFeedback.mediumImpact();
                  }
                  setState(() {});
                },
              ),
            ),
          ),
        ],
      ),

      // ── APPEARANCE ───────────────────────────────────────────

      // Standalone iOS 26+ Native Liquid Glass UI Mode
      if (IosLiquidGlassService.isSupported)
        _SettingsSection(
          category: 'appearance',
          searchTerms: [
            'liquid glass',
            'glass',
            'üveg',
            'ios 26',
            'natív',
            'native',
            'apple',
          ],
          items: [
            PanelButton(
              padding: const EdgeInsets.only(
                  left: 14.0, right: 8.0, top: 4.0, bottom: 4.0),
              onPressed: () {
                _haptic();
                settings.update(iosLiquidGlass: !settings.iosLiquidGlass);
                setState(() {});
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) HomeWidgetSyncService.syncFromContext(context);
                });
              },
              leading:
                  Icon(Icons.blur_on_rounded, size: 22.0, color: iconColor),
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'ios_liquid_glass_title'.i18n,
                    style: TextStyle(color: titleColor),
                  ),
                  const SizedBox(height: 2.0),
                  Text(
                    'ios_liquid_glass_sub'.i18n,
                    style: TextStyle(
                      fontSize: 12.0,
                      fontWeight: FontWeight.w400,
                      color: valueColor,
                    ),
                  ),
                ],
              ),
              trailing: AdaptiveLiquidGlassSwitch(
                value: settings.iosLiquidGlass,
                onChanged: (v) {
                  _haptic();
                  settings.update(iosLiquidGlass: v);
                  setState(() {});
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) HomeWidgetSyncService.syncFromContext(context);
                  });
                },
              ),
            ),
          ],
        ),

      // Theme (dropdown)
      _SettingsSection(
        category: 'appearance',
        searchTerms: ['téma', 'theme', 'sötét', 'világos', 'dark', 'light'],
        items: [
          PanelButton(
            leading: Icon(Icons.wb_sunny_rounded, size: 22.0, color: iconColor),
            title: Text('theme'.i18n, style: TextStyle(color: titleColor)),
            trailing: DropdownButtonHideUnderline(
              child: AdaptiveLiquidGlassDropdown<ThemeMode>(
                value: settings.theme,
                isDense: true,
                borderRadius: BorderRadius.circular(16.0),
                dropdownColor: Theme.of(context).colorScheme.surface,
                icon: Padding(
                  padding: const EdgeInsets.only(left: 4.0),
                  child: Icon(Icons.unfold_more_rounded,
                      size: 18.0, color: chevronColor),
                ),
                style: TextStyle(
                  fontSize: 14.0,
                  fontWeight: FontWeight.w600,
                  color: valueColor,
                ),
                items: [
                  DropdownMenuItem(
                    value: ThemeMode.light,
                    child: Text('light'.i18n),
                  ),
                  DropdownMenuItem(
                    value: ThemeMode.dark,
                    child: Text('dark'.i18n),
                  ),
                  DropdownMenuItem(
                    value: ThemeMode.system,
                    child: Text('system'.i18n),
                  ),
                ],
                onChanged: (v) {
                  if (v == null) return;
                  _haptic();
                  settings.update(theme: v);
                  Provider.of<ThemeModeObserver>(context, listen: false)
                      .changeTheme(v);
                  setState(() {});
                },
              ),
            ),
          ),
        ],
      ),

      // Témaszín
      _SettingsSection(
        category: 'appearance',
        searchTerms: [
          'témaszín',
          'theme color',
          'szín',
          'color',
          'adaptív',
          'adaptive',
          'material you',
        ],
        items: [
          _ThemeColorPicker(
            isOpen: _themeColorOpen,
            onToggle: () => setState(() => _themeColorOpen = !_themeColorOpen),
            selectedColor: settings.adaptiveSeedColor,
            onColorSelected: (color) {
              _haptic();
              settings.update(adaptiveSeedColor: color?.value ?? 0);
              Provider.of<ThemeModeObserver>(context, listen: false)
                  .changeTheme(settings.theme, updateNavbarColor: false);
              setState(() {});
            },
          ),
        ],
      ),

      // Shadow effect
      _SettingsSection(
        category: 'appearance',
        searchTerms: ['árnyék', 'shadow', 'effect'],
        items: [
          PanelButton(
            padding: const EdgeInsets.only(left: 14.0, right: 6.0),
            onPressed: () {
              _haptic();
              settings.update(shadowEffect: !settings.shadowEffect);
              setState(() {});
            },
            title:
                Text("shadow_effect".i18n, style: TextStyle(color: titleColor)),
            leading: Icon(Icons.nightlight_round, size: 22.0, color: iconColor),
            trailing: AdaptiveLiquidGlassSwitch(
              onChanged: (v) {
                _haptic();
                settings.update(shadowEffect: v);
                setState(() {});
              },
              value: settings.shadowEffect,
            ),
          ),
        ],
      ),

      // Navbar style & order
      _SettingsSection(
        category: 'appearance',
        searchTerms: [
          'navbar',
          'navigáció',
          'navigation',
          'lebegő',
          'floating',
          'rögzített',
          'docked',
          'kapszula',
          'pill',
          'top left',
          'bal felső',
          'átrendezés',
          'reorder',
          'menü',
          'menu',
        ],
        items: [
          Opacity(
            opacity: settings.iosLiquidGlass ? 0.38 : 1.0,
            child: IgnorePointer(
              ignoring: settings.iosLiquidGlass,
              child: PanelButton(
                leading: Icon(Icons.space_dashboard_rounded,
                    size: 22.0, color: iconColor),
                title: Text('navbar_style'.i18n,
                    style: TextStyle(color: titleColor)),
                trailing: DropdownButtonHideUnderline(
                  child: AdaptiveLiquidGlassDropdown<String>(
                    value: settings.navbarStyle,
                    isDense: true,
                    borderRadius: BorderRadius.circular(16.0),
                    dropdownColor: Theme.of(context).colorScheme.surface,
                    icon: Padding(
                      padding: const EdgeInsets.only(left: 4.0),
                      child: Icon(Icons.unfold_more_rounded,
                          size: 18.0, color: chevronColor),
                    ),
                    style: TextStyle(
                      fontSize: 14.0,
                      fontWeight: FontWeight.w600,
                      color: valueColor,
                    ),
                    items: [
                      DropdownMenuItem(
                        value: 'floating',
                        child: Text('navbar_style_floating'.i18n),
                      ),
                      DropdownMenuItem(
                        value: 'docked',
                        child: Text('navbar_style_docked'.i18n),
                      ),
                      DropdownMenuItem(
                        value: 'top_left',
                        child: Text('navbar_style_top_left'.i18n),
                      ),
                      DropdownMenuItem(
                        value: 'fab_menu',
                        child: Text('navbar_style_fab_menu'.i18n),
                      ),
                      DropdownMenuItem(
                        value: 'connected',
                        child: Text('navbar_style_connected'.i18n),
                      ),
                      DropdownMenuItem(
                        value: 'morphing',
                        child: Text('navbar_style_morphing'.i18n),
                      ),
                    ],
                    onChanged: (v) {
                      if (v == null) return;
                      _haptic();
                      settings.update(navbarStyle: v);
                      setState(() {});
                    },
                  ),
                ),
              ),
            ),
          ),
          const MenuNavbarOrder(),
          PanelButton(
            onPressed: () async {
              _haptic();
              await Navigator.of(context, rootNavigator: true).push(
                CupertinoPageRoute(
                  builder: (_) => const HomeWidgetCustomizerScreen(),
                ),
              );
              if (mounted) {
                setState(() {});
                HomeWidgetSyncService.syncFromContext(context);
              }
            },
            leading:
                Icon(Icons.widgets_rounded, size: 22.0, color: iconColor),
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('customize_widget'.i18n,
                    style: TextStyle(color: titleColor)),
                const SizedBox(height: 2.0),
                Text(
                  'customize_widget_sub'.i18n,
                  style: TextStyle(
                    fontSize: 12.0,
                    fontWeight: FontWeight.w400,
                    color: valueColor,
                  ),
                ),
              ],
            ),
            trailing: Icon(
              Icons.keyboard_arrow_right_rounded,
              size: 20.0,
              color: chevronColor,
            ),
          ),
        ],
      ),

      // App icon changer + Subject Icon Pack
      _SettingsSection(
        category: 'appearance',
        searchTerms: [
          'ikon',
          'icon',
          'icon pack',
          'ikoncsomag',
          'tantárgy ikon',
          'app icon',
          'alkalmazásikon',
          'logo',
          'szín',
          'stílus',
        ],
        items: [
          const MenuAppIcon(),
          PanelButton(
            leading: Icon(
              SubjectIcon.resolveVariant(
                subjectName: 'matematika',
                context: context,
              ),
              size: 22.0,
              color: iconColor,
            ),
            title: Text('subject_icon_pack'.i18n,
                style: TextStyle(color: titleColor)),
            trailing: DropdownButtonHideUnderline(
              child: AdaptiveLiquidGlassDropdown<IconPack>(
                value: settings.iconPack,
                isDense: true,
                borderRadius: BorderRadius.circular(16.0),
                dropdownColor: Theme.of(context).colorScheme.surface,
                icon: Padding(
                  padding: const EdgeInsets.only(left: 4.0),
                  child: Icon(Icons.unfold_more_rounded,
                      size: 18.0, color: chevronColor),
                ),
                style: TextStyle(
                  fontSize: 14.0,
                  fontWeight: FontWeight.w600,
                  color: valueColor,
                ),
                items: [
                  DropdownMenuItem(
                    value: IconPack.material,
                    child: Text('icon_pack_material'.i18n),
                  ),
                  DropdownMenuItem(
                    value: IconPack.rounded,
                    child: Text('icon_pack_rounded'.i18n),
                  ),
                  DropdownMenuItem(
                    value: IconPack.cupertino,
                    child: Text('icon_pack_cupertino'.i18n),
                  ),
                  DropdownMenuItem(
                    value: IconPack.playful,
                    child: Text('icon_pack_playful'.i18n),
                  ),
                  DropdownMenuItem(
                    value: IconPack.minimal,
                    child: Text('icon_pack_minimal'.i18n),
                  ),
                  DropdownMenuItem(
                    value: IconPack.academic,
                    child: Text('icon_pack_academic'.i18n),
                  ),
                ],
                onChanged: (v) {
                  if (v == null) return;
                  _haptic();
                  settings.update(iconPack: v);
                  setState(() {});
                },
              ),
            ),
          ),
        ],
      ),

      // Rename subjects + teachers
      _SettingsSection(
        category: 'appearance',
        searchTerms: [
          'átnevezés',
          'rename',
          'tantárgy',
          'subject',
          'tanár',
          'teacher'
        ],
        items: [
          PanelButton(
            padding: const EdgeInsets.only(left: 14.0, right: 6.0),
            onPressed: () => _showRenamePickerPopup(),
            trailingDivider: true,
            title: Text("rename_subjects".i18n,
                style: TextStyle(color: titleColor)),
            leading: Icon(Icons.school_outlined, size: 22.0, color: iconColor),
            trailing: AdaptiveLiquidGlassSwitch(
              onChanged: (v) async {
                _haptic();
                settings.update(renamedSubjectsEnabled: v);
                await _convertProviders();
                setState(() {});
              },
              value: settings.renamedSubjectsEnabled,
            ),
          ),
          PanelButton(
            padding: const EdgeInsets.only(left: 14.0, right: 6.0),
            onPressed: () => _showRenamePickerPopup(),
            trailingDivider: true,
            title: Text("rename_teachers".i18n,
                style: TextStyle(color: titleColor)),
            leading: Icon(Icons.person_rounded, size: 22.0, color: iconColor),
            trailing: AdaptiveLiquidGlassSwitch(
              onChanged: (v) async {
                _haptic();
                settings.update(renamedTeachersEnabled: v);
                await _convertProviders();
                setState(() {});
              },
              value: settings.renamedTeachersEnabled,
            ),
          ),
        ],
      ),

      // Live activity color (iOS only)
      if (Platform.isIOS)
        _SettingsSection(
          category: 'appearance',
          searchTerms: ['live activity', 'szín', 'color'],
          items: [
            PanelButton(
              onPressed: () {
                SettingsHelper.liveActivityColor(context);
                setState(() {});
              },
              title: Text("live_activity_color".i18n,
                  style: TextStyle(color: titleColor)),
              leading:
                  Icon(Icons.show_chart_rounded, size: 22.0, color: iconColor),
              trailing: Container(
                margin: const EdgeInsets.only(left: 2.0),
                width: 14.0,
                height: 14.0,
                decoration: BoxDecoration(
                    shape: BoxShape.circle, color: settings.liveActivityColor),
              ),
            ),
          ],
        ),

      // ── GRADES ───────────────────────────────────────────────

      // Rounding + Graph class average
      _SettingsSection(
        category: 'grades',
        searchTerms: [
          'kerekítés',
          'rounding',
          'átlag',
          'osztályátlag',
          'grafikon',
          'graph',
          'class avg'
        ],
        items: [
          _buildSliderCard(
            icon: Icons.commit_rounded,
            label: 'rounding'.i18n,
            valueText:
                (_tempRounding ?? settings.rounding / 10).toStringAsFixed(1),
            value: _tempRounding ?? settings.rounding / 10,
            min: 0.1,
            max: 0.9,
            divisions: 8,
            onChanged: (v) => setState(() => _tempRounding = v),
            onChangeEnd: (v) {
              _haptic();
              settings.update(rounding: (v * 10).toInt());
              setState(() => _tempRounding = null);
            },
          ),
          PanelButton(
            padding: const EdgeInsets.only(left: 14.0, right: 6.0),
            onPressed: () {
              settings.update(graphClassAvg: !settings.graphClassAvg);
              setState(() {});
            },
            title: Text("graph_class_avg".i18n,
                style: TextStyle(color: titleColor)),
            leading:
                Icon(Icons.bar_chart_rounded, size: 22.0, color: iconColor),
            trailing: AdaptiveLiquidGlassSwitch(
              onChanged: (v) {
                _haptic();
                settings.update(graphClassAvg: v);
              },
              value: settings.graphClassAvg,
            ),
          ),
        ],
      ),

      // Surprise grades + Good student
      _SettingsSection(
        category: 'grades',
        searchTerms: [
          'meglepetés',
          'surprise',
          'jegy',
          'grade',
          'ritkaság',
          'jó tanuló',
          'goodstudent',
          'good student'
        ],
        items: [
          PanelButton(
            padding: const EdgeInsets.only(left: 14.0, right: 6.0),
            onPressed: () async {
              SettingsHelper.surpriseGradeRarityText(
                context,
                title: 'rarity_title'.i18n,
                cancel: 'cancel'.i18n,
                done: 'done'.i18n,
                rarities: [
                  "common".i18n,
                  "uncommon".i18n,
                  "rare".i18n,
                  "epic".i18n,
                  "legendary".i18n,
                ],
              );
              setState(() {});
            },
            trailingDivider: true,
            title: Text("surprise_grades".i18n,
                style: TextStyle(color: titleColor)),
            leading:
                Icon(Icons.card_giftcard_rounded, size: 22.0, color: iconColor),
            trailing: AdaptiveLiquidGlassSwitch(
              onChanged: (v) async {
                _haptic();
                settings.update(gradeOpeningFun: v);
                setState(() {});
              },
              value: settings.gradeOpeningFun,
            ),
          ),
          if (settings.gradeOpeningFun) ...[
            PanelButton(
              leading: Icon(Icons.auto_awesome_motion_rounded,
                  size: 22.0, color: iconColor),
              title: Text('surprise_style'.i18n,
                  style: TextStyle(color: titleColor)),
              trailing: DropdownButtonHideUnderline(
                child: AdaptiveLiquidGlassDropdown<String>(
                  value: const {
                    'backpack',
                    'gift_box',
                    'card_flip',
                    'scratch',
                    'slot_spin',
                    'minimal_burst',
                  }.contains(settings.surpriseGradeStyle)
                      ? settings.surpriseGradeStyle
                      : 'backpack',
                  isDense: true,
                  borderRadius: BorderRadius.circular(16.0),
                  dropdownColor: Theme.of(context).colorScheme.surface,
                  icon: Padding(
                    padding: const EdgeInsets.only(left: 4.0),
                    child: Icon(Icons.unfold_more_rounded,
                        size: 18.0, color: chevronColor),
                  ),
                  style: TextStyle(
                    fontSize: 14.0,
                    fontWeight: FontWeight.w600,
                    color: valueColor,
                  ),
                  items: [
                    DropdownMenuItem(
                      value: 'backpack',
                      child: Text('surprise_style_backpack'.i18n),
                    ),
                    DropdownMenuItem(
                      value: 'gift_box',
                      child: Text('surprise_style_gift_box'.i18n),
                    ),
                    DropdownMenuItem(
                      value: 'card_flip',
                      child: Text('surprise_style_card_flip'.i18n),
                    ),
                    DropdownMenuItem(
                      value: 'scratch',
                      child: Text('surprise_style_scratch'.i18n),
                    ),
                    DropdownMenuItem(
                      value: 'slot_spin',
                      child: Text('surprise_style_slot_spin'.i18n),
                    ),
                    DropdownMenuItem(
                      value: 'minimal_burst',
                      child: Text('surprise_style_minimal_burst'.i18n),
                    ),
                  ],
                  onChanged: (v) {
                    if (v == null) return;
                    _haptic();
                    settings.update(surpriseGradeStyle: v);
                    setState(() {});
                  },
                ),
              ),
            ),
            PanelButton(
              onPressed: () {
                _haptic();
                SurpriseGrade.showPreview(context);
              },
              leading: Icon(Icons.play_circle_outline_rounded,
                  size: 22.0, color: iconColor),
              title: Text('surprise_preview'.i18n,
                  style: TextStyle(color: titleColor)),
              trailing: Icon(Icons.keyboard_arrow_right_rounded,
                  size: 20.0, color: chevronColor),
            ),
          ],
          PanelButton(
            padding: const EdgeInsets.only(left: 14.0, right: 6.0),
            onPressed: () async {
              if (!settings.goodStudent) {
                showDialog(
                  context: context,
                  builder: (context) => WillPopScope(
                    onWillPop: () async => false,
                    child: AlertDialog(
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.0)),
                      title: Text("attention".i18n),
                      content: Text("goodstudent_disclaimer".i18n),
                      actions: [
                        ActionButton(
                          label: "understand".i18n,
                          onTap: () {
                            Navigator.of(context).pop();
                            settings.update(goodStudent: true);
                            Provider.of<GradeProvider>(context, listen: false)
                                .convertBySettings();
                            setState(() {});
                          },
                        ),
                      ],
                    ),
                  ),
                );
              } else {
                settings.update(goodStudent: false);
                Provider.of<GradeProvider>(context, listen: false)
                    .convertBySettings();
                setState(() {});
              }
            },
            title:
                Text("goodstudent".i18n, style: TextStyle(color: titleColor)),
            leading:
                Icon(Icons.how_to_reg_rounded, size: 22.0, color: iconColor),
            trailing: AdaptiveLiquidGlassSwitch(
              onChanged: (v) async {
                if (v) {
                  showDialog(
                    context: context,
                    builder: (context) => WillPopScope(
                      onWillPop: () async => false,
                      child: AlertDialog(
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12.0)),
                        title: Text("attention".i18n),
                        content: Text("goodstudent_disclaimer".i18n),
                        actions: [
                          ActionButton(
                            label: "understand".i18n,
                            onTap: () {
                              Navigator.of(context).pop();
                              settings.update(goodStudent: true);
                              Provider.of<GradeProvider>(context, listen: false)
                                  .convertBySettings();
                              setState(() {});
                            },
                          ),
                        ],
                      ),
                    ),
                  );
                } else {
                  settings.update(goodStudent: false);
                  Provider.of<GradeProvider>(context, listen: false)
                      .convertBySettings();
                  setState(() {});
                }
              },
              value: settings.goodStudent,
            ),
          ),
        ],
      ),

      // ── OTHER ────────────────────────────────────────────────

      // Presentation mode
      _SettingsSection(
        category: 'other',
        searchTerms: [
          'bemutató',
          'presentation',
          'privacy',
          'adatok elrejtése'
        ],
        items: [
          PanelButton(
            padding: const EdgeInsets.only(left: 14.0, right: 6.0),
            onPressed: () async {
              _haptic();
              settings.update(presentationMode: !settings.presentationMode);
              setState(() {});
            },
            title:
                Text("presentation".i18n, style: TextStyle(color: titleColor)),
            leading: Icon(Icons.tv_rounded, size: 22.0, color: iconColor),
            trailing: AdaptiveLiquidGlassSwitch(
              onChanged: (v) async {
                _haptic();
                settings.update(presentationMode: v);
                setState(() {});
              },
              value: settings.presentationMode,
            ),
          ),
        ],
      ),

      // Privileged API Hub (Shizuku / Porter / Dhizuku / Shivery / Manual ADB) & Scheduled Auto-Updates
      if (Platform.isAndroid)
        _SettingsSection(
          category: 'other',
          searchTerms: [
            'shizuku',
            'porter',
            'dhizuku',
            'shivery',
            'shevery',
            'adb',
            'manual start',
            'auto update',
            'automatikus frissítés',
            'telepítés',
            'root',
            'ütemezés',
            'schedule',
          ],
          items: [
            // 1. Horizontal Backend Selector Strip
            Padding(
              padding: const EdgeInsets.fromLTRB(14.0, 12.0, 14.0, 8.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'priv_choose_method'.i18n,
                    style: TextStyle(
                      fontSize: 11.0,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.9,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 10.0),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: Row(
                      children: [
                        'shizuku',
                        'porter',
                        'dhizuku',
                        'shevery',
                        'manual_adb',
                      ].map((bId) {
                        final isSelected = settings.privilegedBackend == bId;
                        final bInfo = _shizukuStatus.infoFor(bId);
                        final cs = Theme.of(context).colorScheme;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8.0),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16.0),
                            onTap: () async {
                              _haptic();
                              await settings.update(privilegedBackend: bId);
                              await ShizukuService.syncSchedule(
                                enabled: settings.shizukuAutoUpdate,
                                startHour: settings.shizukuStartHour,
                                endHour: settings.shizukuEndHour,
                                backend: bId,
                              );
                              await _refreshShizukuStatus(backend: bId);
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12.0, vertical: 9.0),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? cs.secondaryContainer
                                    : cs.surfaceContainerHighest
                                        .withValues(alpha: 0.45),
                                borderRadius: BorderRadius.circular(16.0),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  PrivilegedServiceLogo(
                                    backend: bId,
                                    size: 22.0,
                                    showGrantedDot: bInfo.granted,
                                  ),
                                  const SizedBox(width: 8.0),
                                  Text(
                                    _privilegedBackendLabel(bId),
                                    style: TextStyle(
                                      fontSize: 13.0,
                                      fontWeight: isSelected
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                      color: isSelected
                                          ? cs.onSecondaryContainer
                                          : cs.onSurface,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
            ),

            // 2A. Manager Access Tile (Shizuku / Porter / Dhizuku / Shivery)
            if (settings.privilegedBackend != 'manual_adb')
              Builder(
                builder: (context) {
                  final bId = settings.privilegedBackend;
                  final bLabel = _privilegedBackendLabel(bId);
                  final bInfo = _shizukuStatus.infoFor(bId);
                  return PanelButton(
                    onPressed: () async {
                      _haptic();
                      // Request permission FIRST (performs active binder pull + triggers native "Allow Pergamen to access ...?" prompt!)
                      final granted =
                          await ShizukuService.requestPermission(backend: bId);
                      await _refreshShizukuStatus(backend: bId);
                      final updatedInfo = _shizukuStatus.infoFor(bId);

                      if (!granted && !updatedInfo.running) {
                        if (context.mounted) {
                          showDialog(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20.0),
                              ),
                              title: Row(
                                children: [
                                  PrivilegedServiceLogo(
                                      backend: bId, size: 26.0),
                                  const SizedBox(width: 10.0),
                                  Expanded(
                                    child: Text(_sFill(
                                        'priv_not_running_title', [bLabel])),
                                  ),
                                ],
                              ),
                              content: Text(
                                _sFill('priv_not_running_body', [bLabel]),
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.of(ctx).pop(),
                                  child: Text('cancel'.i18n),
                                ),
                                FilledButton(
                                  onPressed: () {
                                    Navigator.of(ctx).pop();
                                    launchUrl(
                                      Uri.parse(_privilegedDownloadUrl(bId)),
                                      mode: LaunchMode.externalApplication,
                                    );
                                  },
                                  child: Text(
                                      _sFill('priv_download_btn', [bLabel])),
                                ),
                              ],
                            ),
                          );
                        }
                        return;
                      }

                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            behavior: SnackBarBehavior.floating,
                            content: Text(
                              granted
                                  ? _sFill('priv_perm_granted_snack', [bLabel])
                                  : _sFill('priv_perm_denied_snack', [bLabel]),
                            ),
                          ),
                        );
                      }
                    },
                    leading: PrivilegedServiceLogo(
                      backend: bId,
                      size: 26.0,
                      showGrantedDot: bInfo.granted,
                    ),
                    title: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _sFill('priv_access_title', [bLabel]),
                          style: TextStyle(color: titleColor),
                        ),
                        Text(
                          bInfo.granted
                              ? 'priv_status_granted'.i18n
                              : (bInfo.running
                                  ? 'priv_status_running_tap'.i18n
                                  : _sFill('priv_status_not_running', [bLabel])),
                          style: TextStyle(
                            fontSize: 12.0,
                            color: bInfo.granted
                                ? Colors.green
                                : Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    trailing: Icon(
                      bInfo.granted
                          ? Icons.check_circle_rounded
                          : Icons.keyboard_arrow_right_rounded,
                      size: 20.0,
                      color: bInfo.granted ? Colors.green : chevronColor,
                    ),
                  );
                },
              ),

            // 2B. Manual ADB Start Card (ADB Command + Copy + Refresh + View Tutorial)
            if (settings.privilegedBackend == 'manual_adb')
              Builder(
                builder: (context) {
                  final cs = Theme.of(context).colorScheme;
                  final mInfo = _shizukuStatus.infoFor('manual_adb');
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(14.0, 4.0, 14.0, 10.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            PrivilegedServiceLogo(
                              backend: 'manual_adb',
                              size: 26.0,
                              showGrantedDot: mInfo.running,
                            ),
                            const SizedBox(width: 12.0),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'priv_manual_title'.i18n,
                                    style: TextStyle(
                                      fontSize: 15.0,
                                      fontWeight: FontWeight.w600,
                                      color: titleColor,
                                    ),
                                  ),
                                  Text(
                                    mInfo.running
                                        ? _sFill('priv_manual_active',
                                            [mInfo.uid.toString()])
                                        : 'priv_manual_inactive'.i18n,
                                    style: TextStyle(
                                      fontSize: 12.0,
                                      color: mInfo.running
                                          ? Colors.green
                                          : cs.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'priv_check_status'.i18n,
                              onPressed: () {
                                _haptic();
                                _refreshShizukuStatus(backend: 'manual_adb');
                              },
                              icon: Icon(
                                Icons.refresh_rounded,
                                size: 20.0,
                                color: iconColor,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8.0),
                        Text(
                          'priv_manual_desc'.i18n,
                          style: TextStyle(
                            fontSize: 12.0,
                            height: 1.35,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 10.0),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12.0),
                          decoration: BoxDecoration(
                            color: cs.surfaceContainerHighest
                                .withValues(alpha: 0.55),
                            borderRadius: BorderRadius.circular(14.0),
                          ),
                          child: SelectableText(
                            _shizukuStatus.adbCommand,
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 11.5,
                              height: 1.35,
                              color: cs.onSurface,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10.0),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.tonalIcon(
                                onPressed: () {
                                  _haptic();
                                  Clipboard.setData(ClipboardData(
                                      text: _shizukuStatus.adbCommand));
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      behavior: SnackBarBehavior.floating,
                                      content: Text('priv_cmd_copied'.i18n),
                                    ),
                                  );
                                },
                                icon:
                                    const Icon(Icons.copy_rounded, size: 17.0),
                                label: Text(
                                  'priv_copy_cmd'.i18n,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8.0),
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: () {
                                  _haptic();
                                  launchUrl(
                                    Uri.parse(
                                        ShizukuService.manualStartTutorialUrl),
                                    mode: LaunchMode.externalApplication,
                                  );
                                },
                                icon: const Icon(Icons.menu_book_rounded,
                                    size: 17.0),
                                label: Text(
                                  'priv_view_tutorial'.i18n,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),

            // 3. Scheduled Auto-Update Toggle & Timeframe
            PanelButton(
              padding: const EdgeInsets.only(left: 14.0, right: 6.0),
              onPressed: () async {
                _haptic();
                final bId = settings.privilegedBackend;
                await _refreshShizukuStatus(backend: bId);
                if (!_shizukuStatus.infoFor(bId).granted &&
                    !_shizukuStatus.anyBackendGranted) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        behavior: SnackBarBehavior.floating,
                        content: Text(_sFill('priv_grant_first_snack',
                            [_privilegedBackendLabel(bId)])),
                      ),
                    );
                  }
                  return;
                }
                final next = !settings.shizukuAutoUpdate;
                await settings.update(shizukuAutoUpdate: next);
                await ShizukuService.syncSchedule(
                  enabled: next,
                  startHour: settings.shizukuStartHour,
                  endHour: settings.shizukuEndHour,
                  backend: bId,
                );
                setState(() {});
              },
              leading: Icon(Icons.system_update_alt_rounded,
                  size: 22.0, color: iconColor),
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('priv_auto_update_title'.i18n,
                      style: TextStyle(color: titleColor)),
                  Text(
                    'priv_auto_update_sub'.i18n,
                    style: TextStyle(
                      fontSize: 11.8,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              trailing: AdaptiveLiquidGlassSwitch(
                value: settings.shizukuAutoUpdate,
                onChanged: (v) async {
                  _haptic();
                  final bId = settings.privilegedBackend;
                  await _refreshShizukuStatus(backend: bId);
                  if (v &&
                      !_shizukuStatus.infoFor(bId).granted &&
                      !_shizukuStatus.anyBackendGranted) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          behavior: SnackBarBehavior.floating,
                          content: Text(_sFill('priv_grant_first_snack',
                              [_privilegedBackendLabel(bId)])),
                        ),
                      );
                    }
                    return;
                  }
                  await settings.update(shizukuAutoUpdate: v);
                  await ShizukuService.syncSchedule(
                    enabled: v,
                    startHour: settings.shizukuStartHour,
                    endHour: settings.shizukuEndHour,
                    backend: bId,
                  );
                  setState(() {});
                },
              ),
            ),
            if (settings.shizukuAutoUpdate)
              PanelButton(
                onPressed: () async {
                  _haptic();
                  final newStart = await _pickHourDialog(
                    context,
                    title: 'priv_window_start'.i18n,
                    currentHour: settings.shizukuStartHour,
                  );
                  if (newStart == null || !context.mounted) return;
                  final newEnd = await _pickHourDialog(
                    context,
                    title: 'priv_window_end'.i18n,
                    currentHour: settings.shizukuEndHour,
                  );
                  if (newEnd == null) return;
                  await settings.update(
                    shizukuStartHour: newStart,
                    shizukuEndHour: newEnd,
                  );
                  await ShizukuService.syncSchedule(
                    enabled: settings.shizukuAutoUpdate,
                    startHour: newStart,
                    endHour: newEnd,
                    backend: settings.privilegedBackend,
                  );
                  if (mounted) setState(() {});
                },
                leading:
                    Icon(Icons.schedule_rounded, size: 22.0, color: iconColor),
                title: Text('priv_window_title'.i18n,
                    style: TextStyle(color: titleColor)),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${settings.shizukuStartHour.toString().padLeft(2, '0')}:00 – ${settings.shizukuEndHour.toString().padLeft(2, '0')}:00',
                      style: TextStyle(
                        fontSize: 14.0,
                        fontWeight: FontWeight.w700,
                        color: valueColor,
                      ),
                    ),
                    const SizedBox(width: 4.0),
                    Icon(Icons.keyboard_arrow_right_rounded,
                        size: 20.0, color: chevronColor),
                  ],
                ),
              ),
          ],
        ),

      // About
      _SettingsSection(
        category: 'about',
        searchTerms: ['discord', 'github', 'névjegy', 'about'],
        items: [
          PanelButton(
            leading: Icon(Icons.alternate_email_rounded,
                size: 22.0, color: iconColor),
            title: Text("Discord", style: TextStyle(color: titleColor)),
            trailing: Icon(Icons.keyboard_arrow_right_rounded,
                size: 20.0, color: chevronColor),
            onPressed: () => launchUrl(
                Uri.parse("https://discord.gg/Nt692QF5ha"),
                mode: LaunchMode.externalApplication),
          ),
          PanelButton(
            leading: Icon(Icons.code_rounded, size: 22.0, color: iconColor),
            title: Text("GitHub", style: TextStyle(color: titleColor)),
            trailing: Icon(Icons.keyboard_arrow_right_rounded,
                size: 20.0, color: chevronColor),
            onPressed: () => launchUrl(
                Uri.parse("https://github.com/materadetzky/pergamen"),
                mode: LaunchMode.externalApplication),
          ),
        ],
      ),
    ];
  }

  // ── WearOS sync section ──────────────────────────────────────────────────

  Widget _buildWearSection(BuildContext context) {
    return Consumer<WearProvider>(
      builder: (context, wear, _) {
        final connected = wear.watchConnected;
        final syncEnabled = wear.syncEnabled;
        final lastSync = wear.lastSync;
        final pendingCode = wear.pendingPairCode;

        // Auto-show pairing modal when a new request arrives (guard: only once per code)
        if (pendingCode != null && pendingCode != _lastShownPairingCode) {
          _lastShownPairingCode = pendingCode;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted) _showPairingDialog(context, wear, pendingCode);
          });
        }

        String lastSyncText = 'Még nem szinkronizált';
        if (lastSync != null) {
          final diff = DateTime.now().difference(lastSync);
          if (diff.inMinutes < 1) {
            lastSyncText = 'Most szinkronizált';
          } else if (diff.inHours < 1) {
            lastSyncText = '${diff.inMinutes} perce';
          } else if (diff.inDays < 1) {
            lastSyncText = '${diff.inHours} órája';
          } else {
            lastSyncText = '${diff.inDays} napja';
          }
        }

        return Padding(
          padding: EdgeInsets.zero,
          child: SplittedPanel(
            padding:
                const EdgeInsets.only(bottom: 14.0, left: 24.0, right: 24.0),
            cardPadding: const EdgeInsets.all(4.0),
            isSeparated: false,
            children: [
              // ── Pairing request banner ──────────────────────────────
              if (pendingCode != null)
                PanelButton(
                  padding: const EdgeInsets.only(left: 14.0, right: 14.0),
                  onPressed: () => _showPairingDialog(context, wear, pendingCode),
                  title: const Text(
                    'WearOS app találva — Csatlakoztatás',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  leading: const Icon(Icons.watch_rounded,
                      size: 22.0, color: Colors.green),
                  trailing: const Icon(Icons.arrow_forward_rounded,
                      size: 18.0, color: Colors.green),
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(12.0),
                    bottom: Radius.circular(4.0),
                  ),
                ),
              // ── Sync toggle ─────────────────────────────────────────
              PanelButton(
                padding: const EdgeInsets.only(left: 14.0, right: 6.0),
                onPressed: () {
                  _haptic();
                  wear.setSyncEnabled(!syncEnabled);
                },
                title: Text(
                  'WearOS szinkronizáció',
                  style: TextStyle(
                    color: AppColors.of(context)
                        .text
                        .withValues(alpha: syncEnabled ? .95 : .25),
                  ),
                ),
                leading: Icon(
                  Icons.watch_rounded,
                  size: 22.0,
                  color: AppColors.of(context)
                      .text
                      .withValues(alpha: syncEnabled ? .95 : .25),
                ),
                trailingDivider: true,
                trailing: AdaptiveLiquidGlassSwitch(
                  onChanged: (v) {
                    _haptic();
                    wear.setSyncEnabled(v);
                  },
                  value: syncEnabled,
                ),
                borderRadius: BorderRadius.vertical(
                  top: pendingCode != null
                      ? Radius.zero
                      : const Radius.circular(12.0),
                  bottom: const Radius.circular(4.0),
                ),
              ),
              PanelButton(
                padding: const EdgeInsets.only(left: 14.0, right: 14.0),
                onPressed: () async {
                  _haptic();
                  await wear.refreshConnection();
                  setState(() {});
                },
                title: Text(
                  connected ? 'Óra csatlakoztatva' : 'Nincs csatlakoztatva',
                  style: TextStyle(
                    color: AppColors.of(context).text.withValues(alpha: .85),
                  ),
                ),
                leading: Icon(
                  connected ? Icons.watch_rounded : Icons.watch_off_rounded,
                  size: 22.0,
                  color: connected
                      ? Colors.green
                      : AppColors.of(context).text.withValues(alpha: .35),
                ),
                trailing: Text(
                  connected ? 'Aktív' : 'Nincs',
                  style: TextStyle(
                    fontSize: 13.0,
                    color: connected
                        ? Colors.green
                        : AppColors.of(context).text.withValues(alpha: .35),
                  ),
                ),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(4.0),
                  bottom: Radius.circular(4.0),
                ),
              ),
              PanelButton(
                padding: const EdgeInsets.only(left: 14.0, right: 14.0),
                onPressed: syncEnabled
                    ? () async {
                        _haptic();
                        await wear.forceSyncToWatch(context);
                        setState(() {});
                      }
                    : null,
                title: Text(
                  'Manuális szinkronizálás',
                  style: TextStyle(
                    color: AppColors.of(context)
                        .text
                        .withValues(alpha: syncEnabled ? .85 : .35),
                  ),
                ),
                leading: Icon(
                  Icons.sync_rounded,
                  size: 22.0,
                  color: AppColors.of(context)
                      .text
                      .withValues(alpha: syncEnabled ? .85 : .35),
                ),
                trailing: Text(
                  lastSyncText,
                  style: TextStyle(
                    fontSize: 12.0,
                    color: AppColors.of(context).text.withValues(alpha: .4),
                  ),
                ),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(4.0),
                  bottom: Radius.circular(12.0),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showPairingDialog(
      BuildContext context, WearProvider wear, String expectedCode) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => _PairingDialog(wear: wear),
    ).then((_) {
      // Reset guard so a future pairing request can auto-show again
      _lastShownPairingCode = null;
    });
  }
}

// ── Inline Theme Color Picker ─────────────────────────────────────────────

class _ThemeColorPicker extends StatelessWidget {
  final bool isOpen;
  final VoidCallback onToggle;
  final Color? selectedColor;
  final void Function(Color?) onColorSelected;

  const _ThemeColorPicker({
    required this.isOpen,
    required this.onToggle,
    required this.selectedColor,
    required this.onColorSelected,
  });

  // Colors in hue order (spectrum: red → pink)
  static const List<Color> _colors = [
    Color(0xFFEF5350), // red
    Color(0xFFFF7043), // deep orange
    Color(0xFFFFA726), // orange
    Color(0xFFFFCA28), // amber
    Color(0xFFD4E157), // lime
    Color(0xFF66BB6A), // green
    Color(0xFF26A69A), // teal
    Color(0xFF29B6F6), // light blue
    Color(0xFF42A5F5), // blue
    Color(0xFF5C6BC0), // indigo
    Color(0xFF7E57C2), // deep purple
    Color(0xFFAB47BC), // purple
    Color(0xFFEC407A), // pink
    Color(0xFF8D6E63), // brown
    Color(0xFF78909C), // blue grey
  ];

  @override
  Widget build(BuildContext context) {
    final textColor = AppColors.of(context).text;
    final accentColor = Theme.of(context).colorScheme.secondary;
    final isSystem = selectedColor == null;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PanelButton(
          onPressed: onToggle,
          title: Text(
            'material_you_color'.i18n,
            style: TextStyle(color: textColor.withValues(alpha: 0.95)),
          ),
          leading: Icon(Icons.color_lens_outlined,
              size: 22.0, color: textColor.withValues(alpha: 0.85)),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 14.0,
                height: 14.0,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              const SizedBox(width: 6.0),
              AnimatedRotation(
                turns: isOpen ? 0.5 : 0.0,
                duration: const Duration(milliseconds: 200),
                child: Icon(Icons.keyboard_arrow_down_rounded,
                    size: 20.0, color: textColor.withValues(alpha: 0.55)),
              ),
            ],
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeInOut,
          child: isOpen
              ? Container(
                  padding: const EdgeInsets.fromLTRB(8.0, 8.0, 8.0, 12.0),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 4.0),
                    child: Row(
                      children: [
                        // System (reset) option
                        _ColorDot(
                          color: Theme.of(context).colorScheme.primary,
                          isSelected: isSystem,
                          isSystem: true,
                          onTap: () => onColorSelected(null),
                          accentColor: accentColor,
                        ),
                        const SizedBox(width: 8.0),
                        // Divider
                        Container(
                          width: 1.5,
                          height: 32.0,
                          margin: const EdgeInsets.symmetric(horizontal: 4.0),
                          decoration: BoxDecoration(
                            color: textColor.withValues(alpha: .15),
                            borderRadius: BorderRadius.circular(1.0),
                          ),
                        ),
                        const SizedBox(width: 8.0),
                        // Color circles
                        for (final c in _colors) ...[
                          _ColorDot(
                            color: c,
                            isSelected: !isSystem &&
                                selectedColor != null &&
                                selectedColor!.value == c.value,
                            isSystem: false,
                            onTap: () => onColorSelected(c),
                            accentColor: accentColor,
                          ),
                          const SizedBox(width: 8.0),
                        ],
                      ],
                    ),
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}

class _ColorDot extends StatelessWidget {
  final Color color;
  final bool isSelected;
  final bool isSystem;
  final VoidCallback onTap;
  final Color accentColor;

  const _ColorDot({
    required this.color,
    required this.isSelected,
    required this.isSystem,
    required this.onTap,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        width: isSelected ? 40.0 : 36.0,
        height: isSelected ? 40.0 : 36.0,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(isSelected ? 14.0 : 18.0),
          color: color,
          border:
              isSelected ? Border.all(color: Colors.white, width: 2.5) : null,
        ),
        child: isSystem
            ? Icon(Icons.smartphone_rounded,
                size: 18.0,
                color: color.computeLuminance() > 0.4
                    ? Colors.black54
                    : Colors.white70)
            : isSelected
                ? const Icon(Icons.check_rounded,
                    size: 18.0, color: Colors.white)
                : null,
      ),
    );
  }
}

// ── Pairing Dialog ────────────────────────────────────────────────────────────

class _PairingDialog extends StatefulWidget {
  final WearProvider wear;
  const _PairingDialog({required this.wear});

  @override
  State<_PairingDialog> createState() => _PairingDialogState();
}

class _PairingDialogState extends State<_PairingDialog> {
  final _codeController = TextEditingController();
  final _focusNode = FocusNode();
  bool _isError = false;

  @override
  void dispose() {
    _codeController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.0)),
      icon: const Icon(Icons.watch_rounded, size: 36.0, color: Colors.green),
      title: const Text(
        'WearOS app találva',
        textAlign: TextAlign.center,
        style: TextStyle(fontWeight: FontWeight.w700),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Add meg az órán megjelenő 6 jegyű kódot a párosításhoz.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13.5),
          ),
          const SizedBox(height: 16.0),
          TextField(
            controller: _codeController,
            focusNode: _focusNode,
            autofocus: true,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            maxLength: 6,
            style: const TextStyle(
                fontSize: 24.0,
                fontWeight: FontWeight.w800,
                letterSpacing: 8.0),
            decoration: InputDecoration(
              hintText: '------',
              counterText: '',
              errorText: _isError ? 'Helytelen kód' : null,
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12.0)),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () {
            widget.wear.dismissPairingRequest();
            Navigator.pop(context);
          },
          child: const Text('Mégse'),
        ),
        FilledButton(
          onPressed: () async {
            final ok = await widget.wear
                .confirmPairing(_codeController.text.trim());
            if (ok) {
              if (mounted) Navigator.pop(context);
            } else {
              setState(() => _isError = true);
              _focusNode.requestFocus();
            }
          },
          child: const Text('Csatlakoztatás'),
        ),
      ],
    );
  }
}
