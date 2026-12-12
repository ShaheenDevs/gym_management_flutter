import 'package:flutter/material.dart';
import 'package:gym_management_flutter/app/app.locator.dart';
import 'package:gym_management_flutter/database/app_database.dart';
import 'package:gym_management_flutter/repositories/dashboard_shortcut_repository.dart';

class PreferenceTab {
  const PreferenceTab({required this.label, required this.icon});

  final String label;
  final IconData icon;

  Tab build({required bool showIcon}) =>
      Tab(icon: showIcon ? Icon(icon) : null, text: label);
}

class PreferenceTabBar extends StatefulWidget implements PreferredSizeWidget {
  const PreferenceTabBar({
    required this.tabs,
    this.showIcons,
    this.isScrollable = false,
    super.key,
  });

  final List<PreferenceTab> tabs;
  final bool? showIcons;
  final bool isScrollable;

  @override
  Size get preferredSize {
    final showIcons = this.showIcons ?? true;
    return TabBar(
      isScrollable: isScrollable,
      tabs: [for (final tab in tabs) tab.build(showIcon: showIcons)],
    ).preferredSize;
  }

  @override
  State<PreferenceTabBar> createState() => _PreferenceTabBarState();
}

class _PreferenceTabBarState extends State<PreferenceTabBar> {
  late Future<bool> _showIcons;

  @override
  void initState() {
    super.initState();
    _showIcons = widget.showIcons == null
        ? _loadPreference()
        : Future.value(widget.showIcons!);
  }

  @override
  void didUpdateWidget(covariant PreferenceTabBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.showIcons != oldWidget.showIcons ||
        (widget.showIcons == null && widget.tabs != oldWidget.tabs)) {
      _showIcons = widget.showIcons == null
          ? _loadPreference()
          : Future.value(widget.showIcons!);
    }
  }

  Future<bool> _loadPreference() =>
      DashboardShortcutRepository(locator<AppDatabase>()).getTabIconsVisible();

  @override
  Widget build(BuildContext context) {
    final visible = widget.showIcons;
    if (visible != null) {
      return _tabBar(visible);
    }
    return FutureBuilder<bool>(
      future: _showIcons,
      initialData: true,
      builder: (context, snapshot) => _tabBar(snapshot.data ?? true),
    );
  }

  Widget _tabBar(bool showIcons) => TabBar(
    isScrollable: widget.isScrollable,
    tabs: [for (final tab in widget.tabs) tab.build(showIcon: showIcons)],
  );
}
