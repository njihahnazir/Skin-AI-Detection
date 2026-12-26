import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/l10n/app_language.dart';
import '../core/theme/app_theme.dart';
import '../features/assistant/floating_skinbot.dart';
import '../features/discover/discover_screen.dart';
import '../features/face_scan/face_scan_screen.dart';
import '../features/home/home_screen.dart';
import '../features/progress/scan_history_screen.dart';
import '../features/questionnaire/questionnaire_screen.dart';
import '../features/skin_profile/skin_profile_screen.dart';

class AppNavigation extends StatefulWidget {
  const AppNavigation({super.key});

  @override
  State<AppNavigation> createState() => _AppNavigationState();
}

class _AppNavigationState extends State<AppNavigation> {
  int _selectedIndex = 0;

  final GlobalKey<DiscoverScreenState> _discoverKey =
      GlobalKey<DiscoverScreenState>();
  final GlobalKey<HomeScreenState> _homeKey = GlobalKey<HomeScreenState>();

  Future<void> _openQuestionnaire() async {
    final result = await Navigator.push<Object?>(
      context,
      MaterialPageRoute(builder: (context) => const QuestionnaireScreen()),
    );

    if (!mounted) return;

    if (result == true || result is String) {
      await _discoverKey.currentState?.refresh();
      await _homeKey.currentState?.refresh();
      if (result == 'discover') {
        _goTo(2);
      } else if (result == 'scan') {
        _goTo(1);
      }
    }
  }

  void _goTo(int index) {
    if (index == _selectedIndex) return;
    HapticFeedback.selectionClick();
    final previous = _selectedIndex;
    setState(() => _selectedIndex = index);

    if (index == 2 && previous != 2) {
      _discoverKey.currentState?.refresh();
    }
    if (index == 0 && previous != 0) {
      _homeKey.currentState?.refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      HomeScreen(
        key: _homeKey,
        onQuestionnaireTap: _openQuestionnaire,
        onScanTap: () => _goTo(1),
        onDiscoverTap: () => _goTo(2),
        onProgressTap: () => _goTo(3),
        onProfileTap: () => _goTo(4),
      ),
      FaceScanScreen(
        isActive: _selectedIndex == 1,
        onNextQuizTap: _openQuestionnaire,
        onNextDiscoverTap: () => _goTo(2),
      ),
      DiscoverScreen(key: _discoverKey, onQuestionnaireTap: _openQuestionnaire),
      ScanHistoryScreen(isActive: _selectedIndex == 3),
      SkinProfileScreen(
        isActive: _selectedIndex == 4,
        onRetakeQuiz: _openQuestionnaire,
      ),
    ];

    return Scaffold(
      backgroundColor: AppTheme.cream,
      extendBody: true,
      body: Stack(
        children: [
          SafeArea(
            bottom: false,
            child: IndexedStack(index: _selectedIndex, children: pages),
          ),
          // Freely draggable emotive AI Robot Mascot ("SkinBot") floating across all tabs!
          const Positioned.fill(
            child: FloatingSkinBot(),
          ),
        ],
      ),
      bottomNavigationBar: _FloatingNavBar(
        selectedIndex: _selectedIndex,
        onSelect: _goTo,
        items: [
          _NavItem(Icons.home_outlined, Icons.home_rounded,
              context.tr('Home', 'Utama')),
          _NavItem(Icons.center_focus_weak, Icons.center_focus_strong,
              context.tr('Scan', 'Imbas')),
          _NavItem(Icons.shopping_bag_outlined, Icons.shopping_bag_rounded,
              context.tr('Discover', 'Produk')),
          _NavItem(Icons.insights_outlined, Icons.insights_rounded,
              context.tr('Progress', 'Kemajuan')),
          _NavItem(Icons.person_outline_rounded, Icons.person_rounded,
              context.tr('Profile', 'Profil')),
        ],
      ),
    );
  }
}

class _NavItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  const _NavItem(this.icon, this.activeIcon, this.label);
}

class _FloatingNavBar extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final List<_NavItem> items;

  const _FloatingNavBar({
    required this.selectedIndex,
    required this.onSelect,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).padding.bottom;

    // Exact CourseFlow bottom bar: clean pure white dock where the active tab
    // expands into a solid #111111 black capsule pill (icon + label) and
    // inactive tabs stay minimal outline icons.
    return Container(
      padding: EdgeInsets.fromLTRB(12, 10, 12, 10 + bottomInset),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppTheme.line, width: 1)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: List.generate(items.length, (i) {
          final item = items[i];
          final active = i == selectedIndex;

          return GestureDetector(
            onTap: () => onSelect(i),
            behavior: HitTestBehavior.opaque,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              padding: EdgeInsets.symmetric(
                horizontal: active ? 16 : 12,
                vertical: 10,
              ),
              decoration: BoxDecoration(
                color: active ? AppTheme.obsidian : Colors.transparent,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    active ? item.activeIcon : item.icon,
                    size: 21,
                    color: active ? Colors.white : AppTheme.muted,
                  ),
                  if (active) ...[
                    const SizedBox(width: 7),
                    Text(
                      item.label,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        }),
      ),
    );
  }
}
