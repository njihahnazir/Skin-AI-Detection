import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/l10n/app_language.dart';
import '../core/theme/app_theme.dart';
import '../core/widgets/app_widgets.dart';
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

    // Signature Apple iOS 26 Ultra-Clear Floating "Sliding Liquid Lens" Dock:
    // Frosted crystal outer capsule + spring-animated luminous glass lens pill
    // gliding smoothly behind the active icon with subtle magnification!
    return Padding(
      padding: EdgeInsets.fromLTRB(14, 0, 14, 12 + bottomInset),
      child: LiquidGlassBox(
        radius: 999,
        blurSigma: 22,
        enableBackdropBlur: true,
        padding: const EdgeInsets.all(5),
        gradient: LinearGradient(
          colors: [
            Colors.white.withValues(alpha: 0.54),
            const Color(0xFFF7F8F2).withValues(alpha: 0.34),
            const Color(0xFFDFEDE0).withValues(alpha: 0.30),
          ],
          stops: const [0.0, 0.54, 1.0],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        shadows: [
          BoxShadow(
            color: const Color(0xFF143219).withValues(alpha: 0.22),
            blurRadius: 34,
            spreadRadius: -5,
            offset: const Offset(0, 16),
          ),
          BoxShadow(
            color: Colors.white.withValues(alpha: 0.80),
            blurRadius: 6,
            offset: const Offset(0, -1),
          ),
        ],
        child: SizedBox(
          height: 54,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final count = items.length;
              final tabWidth = constraints.maxWidth / count;
              return Stack(
                children: [
                  // Spring-animated refractive crystal Liquid Lens bubble
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 380),
                    curve: Curves.easeOutBack,
                    left: selectedIndex * tabWidth,
                    top: 0,
                    bottom: 0,
                    width: tabWidth,
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.white.withValues(alpha: 0.94),
                            const Color(0xFFF4FAF3).withValues(alpha: 0.72),
                            const Color(0xFFDCECD9).withValues(alpha: 0.62),
                          ],
                          stops: const [0.0, 0.55, 1.0],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.96),
                          width: 1.25,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF1A3A20).withValues(alpha: 0.14),
                            blurRadius: 14,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Interactive tab items
                  Row(
                    children: List.generate(count, (i) {
                      final item = items[i];
                      final active = i == selectedIndex;
                      return Expanded(
                        child: GestureDetector(
                          onTap: () => onSelect(i),
                          behavior: HitTestBehavior.opaque,
                          child: AnimatedScale(
                            scale: active ? 1.06 : 1.0,
                            duration: const Duration(milliseconds: 240),
                            curve: Curves.easeOutBack,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  active ? item.activeIcon : item.icon,
                                  size: 20,
                                  color: active
                                      ? AppTheme.deepForest
                                      : AppTheme.muted,
                                ),
                                const SizedBox(height: 2.5),
                                Text(
                                  item.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: active
                                        ? FontWeight.w800
                                        : FontWeight.w600,
                                    color: active
                                        ? AppTheme.deepForest
                                        : AppTheme.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
