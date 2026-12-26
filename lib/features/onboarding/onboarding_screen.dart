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
          accent: const Color(0xFF5A72D6),
          title: context.tr('Meet your skin', 'Kenali kulit anda'),
          body: context.tr(
            'Our AI analyses a selfie to estimate your skin type — Dry, Oily, Normal or Combination.',
            'AI kami menganalisis swafoto untuk menganggar jenis kulit anda — Kering, Berminyak, Normal atau Kombinasi.',
          ),
        ),
        _Slide(
          icon: Icons.quiz_rounded,
          accent: const Color(0xFF7E93EA),
          title: context.tr('Tell us your story', 'Ceritakan kulit anda'),
          body: context.tr(
            'A 2-minute quiz about how your skin feels in real life — aircond, afternoons and all.',
            'Kuiz 2 minit tentang rasa kulit anda dalam kehidupan sebenar — aircond, waktu petang dan lain-lain.',
          ),
        ),
        _Slide(
          icon: Icons.science_rounded,
          accent: const Color(0xFF10B981),
          title: context.tr('Shop smarter', 'Beli dengan bijak'),
          body: context.tr(
            'Get matched products, decode every ingredient and compare side-by-side before you buy.',
            'Dapatkan produk yang sepadan, fahami setiap ramuan dan bandingkan sebelum membeli.',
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
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 28),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnimatedBuilder(
                          animation: _float,
                          builder: (context, child) => Transform.translate(
                            offset: Offset(0, -10 + 20 * _float.value),
                            child: child,
                          ),
                          child: _Orb(icon: s.icon, accent: s.accent),
                        ),
                        const SizedBox(height: 48),
                        Text(
                          s.title,
                          textAlign: TextAlign.center,
                          style: AppTheme.display(34),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          s.body,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 15.5,
                            height: 1.55,
                            color: AppTheme.muted,
                          ),
                        ),
                      ],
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
      width: 250,
      height: 250,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 250,
            height: 250,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  accent.withValues(alpha: 0.22),
                  accent.withValues(alpha: 0.0),
                ],
              ),
            ),
          ),
          Container(
            width: 170,
            height: 170,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: accent.withValues(alpha: 0.25),
                  blurRadius: 40,
                  offset: const Offset(0, 18),
                ),
              ],
            ),
          ),
          Container(
            width: 116,
            height: 116,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [accent, accent.withValues(alpha: 0.65)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Icon(icon, size: 54, color: Colors.white),
          ),
          Positioned(
            top: 34,
            right: 40,
            child: _dot(14, AppTheme.rose),
          ),
          Positioned(
            bottom: 46,
            left: 30,
            child: _dot(10, AppTheme.peach),
          ),
          Positioned(
            bottom: 30,
            right: 60,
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
