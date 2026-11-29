import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:auth_weebi/auth_weebi.dart' show PermissionProvider;
import 'package:web_admin/environment.dart';
import 'package:web_admin/generated/l10n.dart';
import 'package:web_admin/providers/user_data_provider.dart';
import 'package:web_admin/utils/profile_image_provider.dart';

import '../../../core/constants/dimens.dart';
import '../../../core/theme/theme_extensions/app_sidebar_theme.dart';

class SidebarMenuConfig {
  final String uri;
  final IconData icon;
  final String Function(BuildContext context) title;
  final List<SidebarChildMenuConfig> children;

  /// When non-null and returns false, the item is hidden (e.g. billing for users without [Right.read] on billing).
  final bool Function(BuildContext context)? isVisible;

  /// Soft gold treatment to draw attention (e.g. Offres Weebi).
  final bool highlightGold;

  const SidebarMenuConfig({
    required this.uri,
    required this.icon,
    required this.title,
    List<SidebarChildMenuConfig>? children,
    this.isVisible,
    this.highlightGold = false,
  }) : children = children ?? const [];
}

class SidebarChildMenuConfig {
  final String uri;
  final IconData icon;
  final String Function(BuildContext context) title;

  const SidebarChildMenuConfig({
    required this.uri,
    required this.icon,
    required this.title,
  });
}

class Sidebar extends StatefulWidget {
  final bool autoSelectMenu;
  final String? selectedMenuUri;
  final void Function() onAccountButtonPressed;
  final void Function() onLogoutButtonPressed;
  final List<SidebarMenuConfig> sidebarConfigs;

  const Sidebar({
    super.key,
    this.autoSelectMenu = true,
    this.selectedMenuUri,
    required this.onAccountButtonPressed,
    required this.onLogoutButtonPressed,
    required this.sidebarConfigs,
  });

  @override
  State<Sidebar> createState() => _SidebarState();
}

class _SidebarState extends State<Sidebar> {
  final _scrollController = ScrollController();
  String? _appVersion;

  @override
  void initState() {
    super.initState();
    _loadAppVersion();
  }

  Future<void> _loadAppVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (!mounted) return;
      setState(() {
        _appVersion = info.version;
      });
    } catch (_) {
      // Ignore version load errors; keep UI minimal.
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    context.watch<PermissionProvider>();
    final lang = Lang.of(context);
    final mediaQueryData = MediaQuery.of(context);
    final themeData = Theme.of(context);
    final sidebarTheme = themeData.extension<AppSidebarTheme>()!;

    return Drawer(
      child: Column(
        children: [
          Visibility(
            visible: (mediaQueryData.size.width <= kScreenWidthLg),
            child: Container(
              alignment: Alignment.centerLeft,
              height: kToolbarHeight,
              padding: const EdgeInsets.only(left: 8.0),
              child: IconButton(
                onPressed: () {
                  if (Scaffold.of(context).isDrawerOpen) {
                    Scaffold.of(context).closeDrawer();
                  }
                },
                icon: const Icon(Icons.close_rounded),
                color: sidebarTheme.foregroundColor,
                tooltip: lang.closeNavigationMenu,
              ),
            ),
          ),
          Expanded(
            child: Theme(
              data: themeData.copyWith(
                scrollbarTheme: themeData.scrollbarTheme.copyWith(
                  thumbColor: WidgetStateProperty.all(
                    sidebarTheme.foregroundColor.withOpacity(0.2),
                  ),
                ),
              ),
              child: Scrollbar(
                controller: _scrollController,
                child: ListView(
                  controller: _scrollController,
                  padding: EdgeInsets.fromLTRB(
                    sidebarTheme.sidebarLeftPadding,
                    sidebarTheme.sidebarTopPadding,
                    sidebarTheme.sidebarRightPadding,
                    sidebarTheme.sidebarBottomPadding,
                  ),
                  children: [
                    SidebarHeader(
                      onAccountButtonPressed: widget.onAccountButtonPressed,
                      onLogoutButtonPressed: widget.onLogoutButtonPressed,
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8.0),
                      child: Divider(
                        height: 2.0,
                        thickness: 1.0,
                        color: sidebarTheme.foregroundColor.withOpacity(0.5),
                      ),
                    ),
                    _sidebarMenuList(context),
                    Padding(
                      padding: const EdgeInsets.only(top: 16.0),
                      child: Divider(
                        height: 2.0,
                        thickness: 1.0,
                        color: sidebarTheme.foregroundColor.withOpacity(0.3),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 12.0),
                      child: Text(
                        Config.isDev
                            ? Lang.of(context).menuScopeDisclaimerDev
                            : Lang.of(context).menuScopeDisclaimer,
                        style: TextStyle(
                          fontSize: sidebarTheme.menuFontSize - 2,
                          color: sidebarTheme.foregroundColor.withOpacity(0.7),
                          height: 1.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16.0, 8.0, 16.0, 16.0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Web Console v${_appVersion ?? '-'}',
                style: TextStyle(
                  fontSize: sidebarTheme.menuFontSize - 2,
                  color: sidebarTheme.foregroundColor.withValues(alpha: 0.6),
                  height: 1.2,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sidebarMenuList(BuildContext context) {
    final sidebarTheme = Theme.of(context).extension<AppSidebarTheme>()!;

    var currentLocation = widget.selectedMenuUri ?? '';

    if (currentLocation.isEmpty && widget.autoSelectMenu) {
      currentLocation = GoRouter.of(
        context,
      ).routerDelegate.currentConfiguration.uri.toString();
    }

    return Column(
      children: widget.sidebarConfigs
          .map<Widget>((menu) {
            if (menu.isVisible != null && !menu.isVisible!(context)) {
              return const SizedBox.shrink();
            }
            if (menu.children.isEmpty) {
              return _sidebarMenu(
                context,
                EdgeInsets.fromLTRB(
                  sidebarTheme.menuLeftPadding,
                  sidebarTheme.menuTopPadding,
                  sidebarTheme.menuRightPadding,
                  sidebarTheme.menuBottomPadding,
                ),
                menu.uri,
                menu.icon,
                menu.title(context),
                (currentLocation.startsWith(menu.uri)),
                highlightGold: menu.highlightGold,
              );
            } else {
              return _expandableSidebarMenu(
                context,
                EdgeInsets.fromLTRB(
                  sidebarTheme.menuLeftPadding,
                  sidebarTheme.menuTopPadding,
                  sidebarTheme.menuRightPadding,
                  sidebarTheme.menuBottomPadding,
                ),
                menu.uri,
                menu.icon,
                menu.title(context),
                menu.children,
                currentLocation,
              );
            }
          })
          .toList(growable: false),
    );
  }

  Widget _sidebarMenu(
    BuildContext context,
    EdgeInsets padding,
    String uri,
    IconData icon,
    String title,
    bool isSelected, {
    bool highlightGold = false,
  }) {
    final sidebarTheme = Theme.of(context).extension<AppSidebarTheme>()!;
    const gold = Color(0xFFC9A227);
    const goldSoft = Color(0x33D4AF37);
    final textColor = isSelected
        ? sidebarTheme.menuSelectedFontColor
        : highlightGold
        ? gold
        : sidebarTheme.foregroundColor;

    return Padding(
      padding: padding,
      child: Card(
        color: highlightGold && !isSelected ? goldSoft : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(sidebarTheme.menuBorderRadius),
          side: highlightGold
              ? const BorderSide(color: gold, width: 1)
              : BorderSide.none,
        ),
        elevation: 0.0,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          title: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _menuIcon(icon, textColor, sidebarTheme.menuFontSize + 4.0),
              const SizedBox(width: kDefaultPadding * 0.5),
              Flexible(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: sidebarTheme.menuFontSize,
                    color: textColor,
                    fontWeight: highlightGold
                        ? FontWeight.w600
                        : FontWeight.normal,
                  ),
                ),
              ),
            ],
          ),
          onTap: () => GoRouter.of(context).go(uri),
          selected: isSelected,
          selectedTileColor: sidebarTheme.menuSelectedBackgroundColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(sidebarTheme.menuBorderRadius),
          ),
          textColor: textColor,
          hoverColor: sidebarTheme.menuHoverColor,
        ),
      ),
    );
  }

  Widget _expandableSidebarMenu(
    BuildContext context,
    EdgeInsets padding,
    String uri,
    IconData icon,
    String title,
    List<SidebarChildMenuConfig> children,
    String currentLocation,
  ) {
    final themeData = Theme.of(context);
    final sidebarTheme = Theme.of(context).extension<AppSidebarTheme>()!;
    final hasSelectedChild = children.any(
      (e) => currentLocation.startsWith(e.uri),
    );
    final parentTextColor = (hasSelectedChild
        ? sidebarTheme.menuSelectedFontColor
        : sidebarTheme.foregroundColor);

    return Padding(
      padding: padding,
      child: Card(
        color: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(sidebarTheme.menuBorderRadius),
        ),
        elevation: 0.0,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        child: Theme(
          data: themeData.copyWith(
            hoverColor: sidebarTheme.menuExpandedHoverColor,
          ),
          child: ExpansionTile(
            key: UniqueKey(),
            textColor: parentTextColor,
            collapsedTextColor: parentTextColor,
            iconColor: parentTextColor,
            collapsedIconColor: parentTextColor,
            backgroundColor: sidebarTheme.menuExpandedBackgroundColor,
            collapsedBackgroundColor: (hasSelectedChild
                ? sidebarTheme.menuExpandedBackgroundColor
                : Colors.transparent),
            initiallyExpanded: hasSelectedChild,
            childrenPadding: EdgeInsets.only(
              top: sidebarTheme.menuExpandedChildTopPadding,
              bottom: sidebarTheme.menuExpandedChildBottomPadding,
            ),
            title: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _menuIcon(
                  icon,
                  parentTextColor,
                  sidebarTheme.menuFontSize + 4.0,
                ),
                const SizedBox(width: kDefaultPadding * 0.5),
                Text(
                  title,
                  style: TextStyle(fontSize: sidebarTheme.menuFontSize),
                ),
              ],
            ),
            children: children
                .map<Widget>((childMenu) {
                  return _sidebarMenu(
                    context,
                    EdgeInsets.fromLTRB(
                      sidebarTheme.menuExpandedChildLeftPadding,
                      sidebarTheme.menuExpandedChildTopPadding,
                      sidebarTheme.menuExpandedChildRightPadding,
                      sidebarTheme.menuExpandedChildBottomPadding,
                    ),
                    childMenu.uri,
                    childMenu.icon,
                    childMenu.title(context),
                    (currentLocation.startsWith(childMenu.uri)),
                  );
                })
                .toList(growable: false),
          ),
        ),
      ),
    );
  }
}

class SidebarHeader extends StatelessWidget {
  final void Function() onAccountButtonPressed;
  final void Function() onLogoutButtonPressed;

  const SidebarHeader({
    super.key,
    required this.onAccountButtonPressed,
    required this.onLogoutButtonPressed,
  });

  @override
  Widget build(BuildContext context) {
    final lang = Lang.of(context);
    final themeData = Theme.of(context);
    final sidebarTheme = themeData.extension<AppSidebarTheme>()!;

    return Column(
      children: [
        Row(
          children: [
            InkWell(
              onTap: onAccountButtonPressed,
              borderRadius: BorderRadius.circular(20.0),
              child: Selector<UserDataProvider, String>(
                selector: (context, provider) => provider.userProfileImageUrl,
                builder: (context, value, child) {
                  return CircleAvatar(
                    backgroundColor: Colors.white,
                    backgroundImage: profileImageProvider(value),
                    radius: 20.0,
                    child: value.isEmpty
                        ? Icon(
                            Icons.person_rounded,
                            size: 20.0,
                            color: themeData.colorScheme.onSurfaceVariant,
                          )
                        : null,
                  );
                },
              ),
            ),
            const SizedBox(width: kDefaultPadding * 0.5),
            Expanded(
              child: Selector<UserDataProvider, String>(
                selector: (context, provider) => provider.mail,
                builder: (context, value, child) {
                  return Text(
                    '${lang.hi}, $value',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: sidebarTheme.headerUsernameFontSize,
                      color: sidebarTheme.foregroundColor,
                    ),
                  );
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: kDefaultPadding * 0.5),
        Align(
          alignment: Alignment.centerRight,
          child: IntrinsicHeight(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _textButton(
                  themeData,
                  sidebarTheme,
                  Icons.manage_accounts_rounded,
                  lang.account,
                  onAccountButtonPressed,
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4.0),
                  child: VerticalDivider(
                    width: 2.0,
                    thickness: 1.0,
                    color: sidebarTheme.foregroundColor.withOpacity(0.5),
                    indent: kTextPadding,
                    endIndent: kTextPadding,
                  ),
                ),
                _textButton(
                  themeData,
                  sidebarTheme,
                  Icons.login_rounded,
                  lang.logout,
                  onLogoutButtonPressed,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _textButton(
    ThemeData themeData,
    AppSidebarTheme sidebarTheme,
    IconData icon,
    String text,
    void Function() onPressed,
  ) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: sidebarTheme.foregroundColor,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: (sidebarTheme.headerUsernameFontSize + 4.0)),
          const SizedBox(width: kDefaultPadding * 0.5),
          Text(
            text,
            style: TextStyle(fontSize: sidebarTheme.headerUsernameFontSize),
          ),
        ],
      ),
    );
  }
}

/// Material `Icons.map` glyphs do not paint in this app (blank square).
/// Draw the folded-map mark so the drawer entry stays recognizable.
Widget _menuIcon(IconData icon, Color color, double size) {
  if (_isMapIcon(icon)) {
    return CustomPaint(
      size: Size.square(size),
      painter: _FoldedMapIconPainter(color),
    );
  }
  return Icon(icon, size: size, color: color);
}

bool _isMapIcon(IconData icon) {
  return icon.codePoint == Icons.map.codePoint ||
      icon.codePoint == Icons.map_rounded.codePoint ||
      icon.codePoint == Icons.map_outlined.codePoint ||
      icon.codePoint == Icons.map_sharp.codePoint;
}

class _FoldedMapIconPainter extends CustomPainter {
  const _FoldedMapIconPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.shortestSide / 24;
    canvas.save();
    canvas.scale(scale);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    final map = Path()
      ..moveTo(3, 6)
      ..lineTo(9, 4)
      ..lineTo(15, 6)
      ..lineTo(21, 4)
      ..lineTo(21, 18)
      ..lineTo(15, 20)
      ..lineTo(9, 18)
      ..lineTo(3, 20)
      ..close();
    canvas.drawPath(map, stroke);
    canvas.drawLine(const Offset(9, 4), const Offset(9, 18), stroke);
    canvas.drawLine(const Offset(15, 6), const Offset(15, 20), stroke);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _FoldedMapIconPainter oldDelegate) =>
      oldDelegate.color != color;
}
