import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/l10n/app_language.dart';
import '../core/theme/app_theme.dart';
import '../features/guest/guest_setup_sheet.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../services/guest_profile_storage.dart';
import 'app_navigation.dart';

class SkinAiApp extends StatelessWidget {
  final LanguageController language;

  const SkinAiApp({super.key, required this.language});

  @override
  Widget build(BuildContext context) {
    return LanguageScope(
      controller: language,
      child: MaterialApp(
        title: 'Skin Atelier',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        // On desktop/wide browsers, present Skin Atelier inside a crisp iPhone-style
        // rounded bezel over a calm luxury botanical green & silk-cream backdrop!
        builder: (context, child) {
          if (child == null) return const SizedBox.shrink();
          return LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth <= 560) {
                return child;
              }
              return DecoratedBox(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Color(0xFFEDF3EC),
                      Color(0xFFE6EADE),
                      Color(0xFFD5E3D4),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Container(
                      width: 430,
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: AppTheme.cream,
                        borderRadius: BorderRadius.circular(42),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.92),
                          width: 6,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF213720).withValues(alpha: 0.16),
                            blurRadius: 48,
                            spreadRadius: -4,
                            offset: const Offset(0, 22),
                          ),
                          BoxShadow(
                            color: Colors.white.withValues(alpha: 0.65),
                            blurRadius: 12,
                            offset: const Offset(-2, -2),
                          ),
                        ],
                      ),
                      child: child,
                    ),
                  ),
                ),
              );
            },
          );
        },
        home: const _StartGate(),
      ),
    );
  }
}

/// Shows onboarding on first launch, otherwise the main app.
class _StartGate extends StatefulWidget {
  const _StartGate();

  @override
  State<_StartGate> createState() => _StartGateState();
}

class _StartGateState extends State<_StartGate> {
  static const _seenKey = 'skinai_onboarding_seen';
  bool? _seen;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => _seen = prefs.getBool(_seenKey) ?? false);
  }

  Future<void> _finish() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_seenKey, true);
    if (!mounted) return;
    setState(() => _seen = true);
    final existing = await GuestProfileStorage.load();
    if (existing == null && mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          GuestSetupSheet.show(context, canDismiss: true);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_seen == null) {
      return const Scaffold(backgroundColor: AppTheme.cream);
    }
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 500),
      child: _seen!
          ? const AppNavigation()
          : OnboardingScreen(onFinish: _finish),
    );
  }
}
