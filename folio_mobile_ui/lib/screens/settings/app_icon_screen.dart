import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:folio/models/settings.dart';
import 'package:folio/theme/colors/colors.dart';
import 'package:folio_mobile_ui/common/panel/panel_button.dart';
import 'package:folio_mobile_ui/screens/settings/app_icon_data.dart';
import 'package:folio_mobile_ui/screens/settings/app_icon_service.dart';
import 'package:provider/provider.dart';
import 'app_icon_screen.i18n.dart';

String _localizedIconName(AppIconOption opt) =>
    AppIconLocalization('name_${opt.id}').i18n;

String _localizedIconSubtitle(AppIconOption opt) =>
    AppIconLocalization('sub_${opt.id}').i18n;

String _localizedIconCategory(String cat) =>
    AppIconLocalization('cat_$cat').i18n;

class MenuAppIcon extends StatelessWidget {
  const MenuAppIcon({
    super.key,
    this.borderRadius = const BorderRadius.vertical(
      top: Radius.circular(4.0),
      bottom: Radius.circular(4.0),
    ),
  });

  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsProvider>(context);
    final currentOption = AppIconData.getById(settings.appIcon);

    return PanelButton(
      onPressed: () => Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute(builder: (context) => const AppIconScreen()),
      ),
      title: Text(
        "app_icon".i18n,
        style: TextStyle(
          color: AppColors.of(context).text.withValues(alpha: 0.95),
        ),
      ),
      leading: AppIconWidget(
        option: currentOption,
        size: 24.0,
        borderRadius: 6.5,
        showShadow: false,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _localizedIconName(currentOption),
            style: TextStyle(
              fontSize: 14.0,
              color: AppColors.of(context).text.withValues(alpha: 0.7),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 4.0),
          Icon(
            Icons.keyboard_arrow_right_rounded,
            size: 20.0,
            color: AppColors.of(context).text.withValues(alpha: 0.55),
          ),
        ],
      ),
      borderRadius: borderRadius,
    );
  }
}

class AppIconScreen extends StatefulWidget {
  const AppIconScreen({super.key});

  @override
  State<AppIconScreen> createState() => _AppIconScreenState();
}

class _AppIconScreenState extends State<AppIconScreen> {
  String _selectedCategory = 'all';

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsProvider>(context);
    final colorScheme = Theme.of(context).colorScheme;
    final activeOption = AppIconData.getById(settings.appIcon);

    final List<AppIconOption> filteredIcons = _selectedCategory == 'all'
        ? AppIconData.allIcons
        : AppIconData.allIcons
            .where((icon) => icon.category == _selectedCategory)
            .toList();

    final categories = <({String id, String label})>[
      (
        id: 'all',
        label: '${"cat_all".i18n} (${AppIconData.allIcons.length})'
      ),
      (
        id: 'default',
        label:
            '${"cat_default".i18n} (${AppIconData.allIcons.where((i) => i.category == 'default').length})'
      ),
      (
        id: 'colors',
        label:
            '${"cat_colors".i18n} (${AppIconData.allIcons.where((i) => i.category == 'colors').length})'
      ),
      (
        id: 'special',
        label:
            '${"cat_special".i18n} (${AppIconData.allIcons.where((i) => i.category == 'special').length})'
      ),
    ];

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Column(
        children: [
          // ── Unified Material You Rounded Top Header ────────────────────
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: colorScheme.primaryContainer,
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(28.0),
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20.0, 12.0, 20.0, 8.0),
                    child: Row(
                      children: [
                        GestureDetector(
                          onTap: () => Navigator.of(context).maybePop(),
                          child: Container(
                            padding: const EdgeInsets.all(8.0),
                            decoration: BoxDecoration(
                              color: colorScheme.onPrimaryContainer
                                  .withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(12.0),
                            ),
                            child: Icon(
                              Icons.arrow_back_ios_new_rounded,
                              size: 18.0,
                              color: colorScheme.onPrimaryContainer,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12.0),
                        Expanded(
                          child: Text(
                            "app_icon".i18n,
                            style: TextStyle(
                              fontSize: 26.0,
                              fontWeight: FontWeight.w800,
                              color: colorScheme.onPrimaryContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16.0, 4.0, 16.0, 14.0),
                    child: Row(
                      children: categories.map((cat) {
                        final isSelected = _selectedCategory == cat.id;
                        return Padding(
                          padding: const EdgeInsets.only(right: 6.0),
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setState(() => _selectedCategory = cat.id);
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              curve: Curves.easeOutCubic,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14.0, vertical: 8.0),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? colorScheme.secondary
                                        .withValues(alpha: 0.16)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(14.0),
                              ),
                              child: Text(
                                cat.label,
                                style: TextStyle(
                                  fontSize: 13.0,
                                  fontWeight: isSelected
                                      ? FontWeight.w700
                                      : FontWeight.w600,
                                  color: isSelected
                                      ? colorScheme.secondary
                                      : colorScheme.onPrimaryContainer
                                          .withValues(alpha: 0.65),
                                ),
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
          ),

          // ── Scrollable Preview & Clean Material You Icon Grid ──────────
          Expanded(
            child: CustomScrollView(
              physics: const BouncingScrollPhysics(
                  parent: AlwaysScrollableScrollPhysics()),
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20.0, 16.0, 20.0, 8.0),
                    child: Container(
                      padding: const EdgeInsets.all(18.0),
                      decoration: BoxDecoration(
                        color: colorScheme.surfaceContainerHigh,
                        borderRadius: BorderRadius.circular(24.0),
                      ),
                      child: Row(
                        children: [
                          AppIconWidget(
                            option: activeOption,
                            size: 68.0,
                            borderRadius: 17.0,
                            showShadow: true,
                          ),
                          const SizedBox(width: 16.0),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10.0, vertical: 4.0),
                                  decoration: BoxDecoration(
                                    color: colorScheme.secondaryContainer,
                                    borderRadius: BorderRadius.circular(10.0),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.check_circle_rounded,
                                        size: 13.5,
                                        color: colorScheme.onSecondaryContainer,
                                      ),
                                      const SizedBox(width: 5.0),
                                      Text(
                                        "active_icon".i18n,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color:
                                              colorScheme.onSecondaryContainer,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 8.0),
                                Text(
                                  _localizedIconName(activeOption),
                                  style: TextStyle(
                                    fontSize: 18.0,
                                    fontWeight: FontWeight.w800,
                                    color: colorScheme.onSurface,
                                  ),
                                ),
                                const SizedBox(height: 2.0),
                                Text(
                                  "${_localizedIconCategory(activeOption.category)} • ${_localizedIconSubtitle(activeOption)}",
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    20.0,
                    10.0,
                    20.0,
                    MediaQuery.of(context).padding.bottom + 28.0,
                  ),
                  sliver: SliverGrid(
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      crossAxisSpacing: 10.0,
                      mainAxisSpacing: 10.0,
                      childAspectRatio: 0.84,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final option = filteredIcons[index];
                        final isSelected = (option.id == settings.appIcon) ||
                            (settings.appIcon == 'folio_default' &&
                                option.id == 'default');

                        return GestureDetector(
                          onTap: () async {
                            HapticFeedback.selectionClick();
                            settings.update(appIcon: option.id);
                            await AppIconService.setAppIcon(option.id);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).clearSnackBars();
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  behavior: SnackBarBehavior.floating,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14.0),
                                  ),
                                  content: Row(
                                    children: [
                                      AppIconWidget(
                                        option: option,
                                        size: 24.0,
                                        borderRadius: 6.5,
                                        showShadow: false,
                                      ),
                                      const SizedBox(width: 12.0),
                                      Expanded(
                                        child: Text(
                                          AppIconLocalization(
                                                  "icon_applied".i18n)
                                              .fill(
                                                  [_localizedIconName(option)]),
                                        ),
                                      ),
                                    ],
                                  ),
                                  duration: const Duration(seconds: 2),
                                ),
                              );
                            }
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOutCubic,
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? colorScheme.secondaryContainer
                                  : colorScheme.surfaceContainerHigh
                                      .withValues(alpha: 0.65),
                              borderRadius: BorderRadius.circular(22.0),
                            ),
                            padding: const EdgeInsets.symmetric(
                                vertical: 12.0, horizontal: 8.0),
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    AppIconWidget(
                                      option: option,
                                      size: 54.0,
                                      borderRadius: 14.0,
                                      showShadow: true,
                                    ),
                                    const SizedBox(height: 9.0),
                                    Text(
                                      _localizedIconName(option),
                                      textAlign: TextAlign.center,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12.0,
                                        fontWeight: isSelected
                                            ? FontWeight.w700
                                            : FontWeight.w600,
                                        color: isSelected
                                            ? colorScheme.onSecondaryContainer
                                            : colorScheme.onSurface,
                                      ),
                                    ),
                                  ],
                                ),
                                if (isSelected)
                                  Positioned(
                                    top: 0.0,
                                    right: 2.0,
                                    child: Container(
                                      padding: const EdgeInsets.all(3.5),
                                      decoration: BoxDecoration(
                                        color: colorScheme.primary,
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        Icons.check_rounded,
                                        size: 11.0,
                                        color: colorScheme.onPrimary,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                      childCount: filteredIcons.length,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
