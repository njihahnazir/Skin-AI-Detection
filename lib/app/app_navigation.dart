import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/l10n/app_language.dart';
import '../core/theme/app_theme.dart';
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
      body: SafeArea(
        bottom: false,
        child: IndexedStack(index: _selectedIndex, children: pages),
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

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 12 + bottomInset),
      child: Container(
        height: 70,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.96),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: AppTheme.line, width: 1.1),
          boxShadow: [
            BoxShadow(
              color: AppTheme.plum.withValues(alpha: 0.10),
              blurRadius: 28,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Row(
          children: List.generate(items.length, (i) {
            final item = items[i];
            final active = i == selectedIndex;

            // Centre "Scan" button uses Verdikt obsidian circle (glows periwinkle when active).
            if (i == 1) {
              return Expanded(
                child: GestureDetector(
                  onTap: () => onSelect(i),
                  behavior: HitTestBehavior.opaque,
                  child: Center(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: active
                            ? AppTheme.heroGradient
                            : AppTheme.obsidianGradient,
                        boxShadow: AppTheme.glowShadow,
                      ),
                      child: Icon(
                        active ? item.activeIcon : item.icon,
                        color: Colors.white,
                        size: 25,
                      ),
                    ),
                  ),
                ),
              );
            }

            return Expanded(
              child: GestureDetector(
                onTap: () => onSelect(i),
                behavior: HitTestBehavior.opaque,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      curve: Curves.easeOutCubic,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: active
                            ? AppTheme.plum.withValues(alpha: 0.13)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Icon(
                        active ? item.activeIcon : item.icon,
                        size: 22,
                        color: active ? AppTheme.plum : AppTheme.muted,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      item.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                        color: active ? AppTheme.ink : AppTheme.muted,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}
