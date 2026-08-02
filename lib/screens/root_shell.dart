import 'package:flutter/material.dart';
import '../main.dart';
import '../theme/app_theme.dart';
import 'home_screen.dart';
import 'history_screen.dart';
import 'insights_screen.dart';
import 'chat_screen.dart';
import 'camera_screen.dart';

/// Bottom-nav shell wrapping the 4 primary tabs + central Snap action.
/// The active tab is driven by [services.navTab] so any screen in the app
/// can switch tabs programmatically.
class RootShell extends StatefulWidget {
  const RootShell({super.key});
  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> {
  @override
  void initState() {
    super.initState();
    services.navTab.addListener(_onTabChanged);
  }

  @override
  void dispose() {
    services.navTab.removeListener(_onTabChanged);
    super.dispose();
  }

  void _onTabChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _openCamera() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const CameraScreen()),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final index = services.navTab.value;
    return Scaffold(
      body: IndexedStack(
        index: index,
        children: const [
          HomeScreen(),
          HistoryScreen(),
          SizedBox.shrink(),
          InsightsScreen(),
          ChatScreen(),
        ],
      ),
      bottomNavigationBar: _NavBar(
        index: index,
        onTap: (i) {
          if (i == 2) {
            _openCamera();
            return;
          }
          services.navTab.value = i;
        },
      ),
    );
  }
}

/// Bottom navigation — designed in the spirit of Apple Health / Cal AI /
/// Linear. White floating bar, equal-weight cells with constant labels,
/// outline→filled icon transition on active, single brand-green camera FAB
/// that breaks gently above the bar as the unmistakable primary action.
class _NavBar extends StatelessWidget {
  final int index;
  final ValueChanged<int> onTap;
  const _NavBar({required this.index, required this.onTap});

  static const _items = <_NavItem>[
    _NavItem(
      label: 'Today',
      iconInactive: Icons.home_outlined,
      iconActive: Icons.home_rounded,
    ),
    _NavItem(
      label: 'History',
      iconInactive: Icons.calendar_today_outlined,
      iconActive: Icons.calendar_today_rounded,
    ),
    _NavItem(label: 'Snap', iconInactive: Icons.camera_alt_rounded, iconActive: Icons.camera_alt_rounded, isCenter: true),
    _NavItem(
      label: 'Insights',
      iconInactive: Icons.bar_chart_outlined,
      iconActive: Icons.bar_chart_rounded,
    ),
    _NavItem(
      label: 'Chat',
      iconInactive: Icons.chat_bubble_outline_rounded,
      iconActive: Icons.chat_bubble_rounded,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    // We do NOT wrap in SafeArea — the white container extends edge-to-edge
    // and down through the system gesture area so the page canvas never
    // shows below the bar. Internal padding bumps the icons up to clear
    // the home indicator.
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    return Container(
      decoration: const BoxDecoration(
        color: AppTheme.surface,
        border: Border(top: BorderSide(color: AppTheme.line)),
      ),
      padding: EdgeInsets.fromLTRB(4, 6, 4, 8 + bottomInset),
      child: Stack(
        alignment: Alignment.topCenter,
        clipBehavior: Clip.none,
        children: [
          Row(
            children: [
              for (var i = 0; i < _items.length; i++)
                Expanded(
                  child: _items[i].isCenter
                      ? const SizedBox.shrink()
                      : _NavCell(
                          item: _items[i],
                          active: index == i,
                          onTap: () => onTap(i),
                        ),
                ),
            ],
          ),
          Positioned(
            top: -12,
            child: _CenterFab(onTap: () => onTap(2)),
          ),
        ],
      ),
    );
  }
}

class _NavItem {
  final String label;
  final IconData iconInactive;
  final IconData iconActive;
  final bool isCenter;
  const _NavItem({
    required this.label,
    required this.iconInactive,
    required this.iconActive,
    this.isCenter = false,
  });
}

class _NavCell extends StatelessWidget {
  final _NavItem item;
  final bool active;
  final VoidCallback onTap;
  const _NavCell({
    required this.item,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        height: 56,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            // 3px green indicator pill — appears above the icon on the active tab.
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              width: active ? 22 : 0,
              height: 3,
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: AppTheme.green,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            Icon(
              active ? item.iconActive : item.iconInactive,
              size: 22,
              color: active ? AppTheme.green : AppTheme.muted,
            ),
            const SizedBox(height: 3),
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 220),
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 10.5,
                fontWeight: active ? FontWeight.w800 : FontWeight.w500,
                color: active ? AppTheme.green : AppTheme.muted,
                letterSpacing: 0.1,
              ),
              child: Text(item.label),
            ),
          ],
        ),
      ),
    );
  }
}

class _CenterFab extends StatefulWidget {
  final VoidCallback onTap;
  const _CenterFab({required this.onTap});
  @override
  State<_CenterFab> createState() => _CenterFabState();
}

class _CenterFabState extends State<_CenterFab> {
  bool _pressed = false;
  @override
  Widget build(BuildContext context) {
    // Light-nav FAB — green-gradient rounded square that lifts slightly
    // above the bar. The brand-coloured anchor of the navigation.
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapCancel: () => setState(() => _pressed = false),
      onTapUp: (_) => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        duration: const Duration(milliseconds: 120),
        scale: _pressed ? 0.94 : 1.0,
        child: Container(
          width: 54,
          height: 54,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppTheme.green, AppTheme.greenAccent],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: AppTheme.green.withValues(alpha: 0.45),
                blurRadius: 22,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: const Icon(
            Icons.camera_alt_rounded,
            color: Colors.white,
            size: 24,
          ),
        ),
      ),
    );
  }
}
