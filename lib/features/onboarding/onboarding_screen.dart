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
          accent: const Color(0xFF141414),
          title: context.tr('Meet your skin', 'Kenali kulit anda'),
          body: context.tr(
            'Our AI analyses a selfie to estimate your skin type — Dry, Oily, Normal or Combination.',
            'AI kami menganalisis swafoto untuk menganggar jenis kulit anda — Kering, Berminyak, Normal atau Kombinasi.',
          ),
        ),
        _Slide(
          icon: Icons.quiz_rounded,
          accent: const Color(0xFF27272A),
          title: context.tr('Tell us your story', 'Ceritakan kulit anda'),
          body: context.tr(
            'A 2-minute quiz about how your skin feels in real life — aircond, afternoons and all.',
            'Kuiz 2 minit tentang rasa kulit anda dalam kehidupan sebenar — aircond, waktu petang dan lain-lain.',
          ),
        ),
        _Slide(
          icon: Icons.auto_fix_high_rounded,
          accent: const Color(0xFF111111),
          title: context.tr('Shop smarter', 'Beli dengan bijak'),
          body: context.tr(
            'Browse 356 Watsons products, decode every INCI ingredient, and preview your 5-year AI glow.',
            'Teroka 356 produk Watsons, fahami setiap ramuan INCI dan lihat simulasi kulit 5 tahun AI.',
          ),
        ),
      ];

  void _next(int total) {
    if (_page < total - 1) {
      _controller.nextPage(
        duration: const Duration(milliseconds: 450),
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
                padding: const EdgeInsets.fromLTRB(22, 12, 12, 0),
                child: Row(
                  children: [
                    const VerdiktBracketMark(size: 30, color: AppTheme.plum),
                    const SizedBox(width: 9),
                    Text(
                      'SkinAI',
                      style: AppTheme.display(22, color: AppTheme.ink),
                    ),
                    const Spacer(),
                    const LanguageToggle(),
                    TextButton(
                      onPressed: widget.onFinish,
                      child: Text(context.tr('Skip', 'Langkau')),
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
                        vertical: 12,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          AnimatedBuilder(
                            animation: _float,
                            builder: (context, child) => Transform.translate(
                              offset: Offset(0, -8 + 16 * _float.value),
                              child: child,
                            ),
                            child: _Orb(icon: s.icon, accent: s.accent),
                          ),
                          const SizedBox(height: 28),
                          Text(
                            s.title,
                            textAlign: TextAlign.center,
                            style: AppTheme.display(30),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            s.body,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 14.5,
                              height: 1.5,
                              color: AppTheme.muted,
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
                  duration: const Duration(milliseconds: 300),
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: active ? 26 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: active ? AppTheme.plum : AppTheme.line,
                    borderRadius: BorderRadius.circular(8),
                  ),
                );
              }),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
              child: GradientButton(
                label: isLast
                    ? context.tr('Get started', 'Mula sekarang')
                    : context.tr('Next', 'Seterusnya'),
                icon: isLast ? Icons.auto_awesome : Icons.arrow_forward_rounded,
                onPressed: () => _next(slides.length),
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
  final Color accent;
  final String title;
  final String body;
  const _Slide({
    required this.icon,
    required this.accent,
    required this.title,
    required this.body,
  });
}

class _Orb extends StatelessWidget {
  final IconData icon;
  final Color accent;
  const _Orb({required this.icon, required this.accent});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 200,
      height: 200,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 200,
            height: 200,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  accent.withValues(alpha: 0.14),
                  accent.withValues(alpha: 0.0),
                ],
              ),
            ),
          ),
          Container(
            width: 144,
            height: 144,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppTheme.sand,
            ),
          ),
          Container(
            width: 100,
            height: 100,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [accent, accent.withValues(alpha: 0.8)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Icon(icon, size: 46, color: Colors.white),
          ),
          Positioned(
            top: 26,
            right: 32,
            child: _dot(12, AppTheme.peach),
          ),
          Positioned(
            bottom: 34,
            left: 24,
            child: _dot(9, AppTheme.obsidian),
          ),
          Positioned(
            bottom: 24,
            right: 48,
            child: _dot(7, accent),
          ),
        ],
      ),
    );
  }

  Widget _dot(double size, Color color) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      );
}
