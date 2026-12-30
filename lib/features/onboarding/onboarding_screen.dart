import 'package:flutter/material.dart';

import '../../core/l10n/app_language.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';

class OnboardingScreen extends StatefulWidget {
  final VoidCallback onFinish;

  const OnboardingScreen({super.key, required this.onFinish});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with SingleTickerProviderStateMixin {
  final PageController _controller = PageController();
  late final AnimationController _float;
  int _page = 0;

  @override
  void initState() {
    super.initState();
    _float = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    _float.dispose();
    super.dispose();
  }

  List<_Slide> _slides(BuildContext context) => [
        _Slide(
          icon: Icons.center_focus_strong_rounded,
          title: context.tr('Meet your skin', 'Kenali kulit anda'),
          body: context.tr(
            'Take one selfie and our on-device model estimates whether your skin leans Dry, Oily, Normal, or Combination.',
            'Ambil satu swafoto dan model dalam peranti kami menganggar sama ada kulit anda Kering, Berminyak, Normal, atau Kombinasi.',
          ),
        ),
        _Slide(
          icon: Icons.quiz_rounded,
          title: context.tr('Eight quick questions', 'Lapan soalan ringkas'),
          body: context.tr(
            'Tell us how your face feels after washing, in aircond, and by afternoon. Takes under two minutes.',
            'Beritahu rasa kulit anda selepas mencuci, dalam aircond, dan waktu petang. Kurang dua minit sahaja.',
          ),
        ),
        _Slide(
          icon: Icons.auto_fix_high_rounded,
          title: context.tr('Buy what actually fits', 'Pilih yang betul-betul sesuai'),
          body: context.tr(
            'Compare 1,160+ Watsons Malaysia products, read every ingredient in plain language, and log your daily routine.',
            'Bandingkan 1,160+ produk Watsons Malaysia, semak ramuan dengan bahasa mudah, dan rekod rutin harian anda.',
          ),
        ),
      ];

  void _next(int total) {
    if (_page < total - 1) {
      _controller.nextPage(
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      );
    } else {
      widget.onFinish();
    }
  }

  @override
  Widget build(BuildContext context) {
    final slides = _slides(context);
    final isLast = _page == slides.length - 1;

    return Scaffold(
      backgroundColor: AppTheme.cream,
      body: VerdiktAuraBackdrop(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 16, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Skin Atelier',
                          maxLines: 1,
                          style: AppTheme.editorial(
                            24,
                            color: const Color(0xFF142117),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const LanguageToggle(),
                    const SizedBox(width: 4),
                    TextButton(
                      onPressed: widget.onFinish,
                      child: Text(
                        context.tr('Skip', 'Langkau'),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF254D2E),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _controller,
                  itemCount: slides.length,
                  onPageChanged: (i) => setState(() => _page = i),
                  itemBuilder: (context, i) {
                    final s = slides[i];
                    return Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 28,
                          vertical: 16,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AnimatedBuilder(
                              animation: _float,
                              builder: (context, child) => Transform.translate(
                                offset: Offset(0, -6 + 12 * _float.value),
                                child: child,
                              ),
                              child: _CrystalOrb(icon: s.icon),
                            ),
                            const SizedBox(height: 30),
                            Text(
                              s.title,
                              textAlign: TextAlign.center,
                              style: AppTheme.editorial(
                                30,
                                color: const Color(0xFF142117),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              s.body,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 14.2,
                                height: 1.55,
                                color: Color(0xFF4E6251),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(slides.length, (i) {
                  final active = i == _page;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 280),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: active ? 24 : 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: active
                          ? const Color(0xFF1C3A23)
                          : const Color(0xFF1C3A23).withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  );
                }),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
                child: Pressable(
                  onTap: () => _next(slides.length),
                  child: Container(
                    height: 52,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: const Color(0xFF1C3A23),
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: AppTheme.glowShadow,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          isLast
                              ? context.tr('Get started', 'Mula sekarang')
                              : context.tr('Continue', 'Teruskan'),
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(
                          Icons.arrow_forward_rounded,
                          size: 18,
                          color: Colors.white,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Slide {
  final IconData icon;
  final String title;
  final String body;
  const _Slide({
    required this.icon,
    required this.title,
    required this.body,
  });
}

class _CrystalOrb extends StatelessWidget {
  final IconData icon;
  const _CrystalOrb({required this.icon});

  @override
  Widget build(BuildContext context) {
    return LiquidGlassBox(
      radius: 999,
      blurSigma: 28,
      padding: const EdgeInsets.all(24),
      child: Container(
        width: 112,
        height: 112,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: AppTheme.emeraldGlassGradient,
          boxShadow: AppTheme.glowShadow,
        ),
        child: Icon(icon, size: 46, color: Colors.white),
      ),
    );
  }
}
