import '../../core/widgets/platform_scan_image.dart';
import '../../services/guest_profile_storage.dart';
import '../../services/routine_storage.dart';
import '../../services/supabase_analytics_service.dart';
import '../guest/guest_setup_sheet.dart';
import '../passport/skin_passport_screen.dart';
import '../privacy/pdpa_privacy_sheet.dart';

import 'package:flutter/material.dart';

import '../../core/l10n/app_language.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';
import '../../services/questionnaire_storage.dart';
import '../../services/scan_history_storage.dart';
import '../questionnaire/questionnaire_data.dart';

class SkinProfileScreen extends StatefulWidget {
  final bool isActive;
  final VoidCallback? onRetakeQuiz;

  const SkinProfileScreen({
    super.key,
    required this.isActive,
    this.onRetakeQuiz,
  });

  @override
  State<SkinProfileScreen> createState() => _SkinProfileScreenState();
}

class _SkinProfileScreenState extends State<SkinProfileScreen> {
  final ScanHistoryStorage _scanStorage = ScanHistoryStorage();
  Future<_ProfileBundle>? _bundleFuture;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant SkinProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isActive && widget.isActive) {
      _refreshProfile();
    }
  }

  void _load() {
    _bundleFuture = _fetchBundle();
  }

  void _refreshProfile() {
    setState(_load);
  }

  Future<_ProfileBundle> _fetchBundle() async {
    final guest = await GuestProfileStorage.load();
    final boothStats = await GuestProfileStorage.loadBoothStats();
    final answers = await QuestionnaireStorage.loadAnswers();
    final scans = await _scanStorage.getScans();
    final selectedKey = await _scanStorage.getSelectedScanKey();
    final analyticsOptIn = await SupabaseAnalyticsService.loadConsent();
    return _ProfileBundle(
      guest: guest,
      boothStats: boothStats,
      answers: answers,
      scans: scans,
      selectedScanKey: selectedKey,
      analyticsOptIn: analyticsOptIn,
    );
  }

  Future<void> _confirmResetAllData() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          context.tr('Reset All App Data?', 'Tetapkan Semula Semua Data?'),
        ),
        content: Text(
          context.tr(
            'This will clear your saved skin quiz history and facial scan records so you can start fresh.',
            'Semua rekod kuiz kulit dan sejarah imbasan wajah akan dipadam supaya anda boleh bermula baharu.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(context.tr('Cancel', 'Batal')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              context.tr('Reset Everything', 'Padam Semua'),
              style: const TextStyle(color: AppTheme.danger),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    await QuestionnaireStorage.deleteAllAnswers();
    await _scanStorage.clearHistory();
    await RoutineStorage.clearAll();
    if (!mounted) return;
    _refreshProfile();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          context.tr(
            'All profile & scan data cleared.',
            'Semua data profil & imbasan telah dipadam.',
          ),
        ),
      ),
    );
  }

  String _translateValue(BuildContext context, dynamic value) {
    if (value == null) return context.tr('Not provided', 'Tiada');
    if (value is List) {
      if (value.isEmpty) return context.tr('None', 'Tiada');
      return value.map((e) => _translateValue(context, e)).join(', ');
    }
    final s = value.toString().trim();
    if (s.isEmpty) return context.tr('Not provided', 'Tiada');
    if (!context.isMalay) return s;

    switch (s) {
      case 'Yes':
        return 'Ya';
      case 'No':
        return 'Tidak';
      case 'Not sure':
        return 'Kurang pasti';
      case 'Often':
        return 'Kerap';
      case 'Sometimes':
        return 'Kadang-kadang';
      case 'Rarely':
        return 'Jarang';
      case 'Never':
        return 'Tidak pernah';
      case 'Always':
        return 'Sentiasa';
      case 'Below RM30':
        return 'Bawah RM30';
      case 'Above RM100':
        return 'Atas RM100';
      default:
        return QuestionnaireData.translateConcern(s, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.cream,
      appBar: AppBar(
        title: Text(
          context.tr('My Skin Profile', 'Profil Kulit Saya'),
          style: AppTheme.editorial(23),
        ),
        actions: [
          const LanguageToggle(),
          const SizedBox(width: 6),
          GlassCircleButton(
            tooltip: context.tr('Refresh', 'Segar semula'),
            size: 36,
            icon: Icons.refresh_rounded,
            onTap: _refreshProfile,
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: VerdiktAuraBackdrop(
        child: FutureBuilder<_ProfileBundle>(
        future: _bundleFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError || snapshot.data == null) {
            return EmptyState(
              icon: Icons.error_outline,
              title: context.tr('Unable to Load Profile', 'Gagal Memuatkan Profil'),
              message: context.tr(
                'Please try refreshing.',
                'Sila cuba segar semula halaman ini.',
              ),
              actionLabel: context.tr('Refresh', 'Segar Semula'),
              onAction: _refreshProfile,
            );
          }

          final bundle = snapshot.data!;
          final answers = bundle.answers;

          if (answers == null) {
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 120),
              children: [
                EmptyState(
                  icon: Icons.person_outline_rounded,
                  title: context.tr('No Skin Profile Yet', 'Tiada Profil Kulit Lagi'),
                  message: context.tr(
                    'Complete our 2-minute Skin Quiz to build your personalised profile, routine and product preferences.',
                    'Lengkapkan Kuiz Kulit 2 minit untuk membina profil peribadi, rutin dan pilihan produk anda.',
                  ),
                  actionLabel: widget.onRetakeQuiz != null
                      ? context.tr('Start Skin Quiz', 'Mula Kuiz Kulit')
                      : null,
                  onAction: widget.onRetakeQuiz,
                ),
                const SizedBox(height: 16),
                _buildSettingsCard(context, bundle.analyticsOptIn),
              ],
            );
          }

          return _buildProfileContent(context, bundle);
        },
      ),
      ),
    );
  }

  Widget _buildProfileContent(BuildContext context, _ProfileBundle bundle) {
    final answers = bundle.answers!;
    final scans = bundle.scans;
    final quizType = answers['skinType']?.toString() ?? 'Normal';
    final quizStyle = SkinTypeStyle.of(quizType);

    final concerns = answers['skinConcerns'] is List
        ? (answers['skinConcerns'] as List).map((e) => e.toString()).toList()
        : <String>[];
    final sensitivity = answers['sensitivity']?.toString() ?? 'Never';
    final routine = answers['skincareRoutine'] is Map
        ? Map<String, dynamic>.from(answers['skincareRoutine'] as Map)
        : <String, dynamic>{};

    ScanRecord? activeScan;
    if (bundle.selectedScanKey != null) {
      for (final s in scans) {
        if (_scanStorage.scanKey(s) == bundle.selectedScanKey) {
          activeScan = s;
          break;
        }
      }
    }
    activeScan ??= scans.isNotEmpty ? scans.first : null;

    final confirmedByAi = activeScan != null &&
        activeScan.confidence >= 80 &&
        activeScan.skinType.toLowerCase() == quizType.toLowerCase();

    return RefreshIndicator(
      onRefresh: () async => _refreshProfile(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
        children: [
          // HERO CARD
          FadeSlideIn(
            index: 0,
            child: SoftCard(
              gradient: AppTheme.heroGradient,
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 58,
                        height: 58,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.18),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          quizStyle.icon,
                          color: Colors.white,
                          size: 30,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.tr(
                                'PERSONAL SKIN PROFILE',
                                'PROFIL KULIT PERIBADI',
                              ),
                              style: const TextStyle(
                                color: AppTheme.peach,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.1,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              context.tr(
                                '${quizStyle.en} Skin',
                                'Kulit ${quizStyle.ms}',
                              ),
                              style: AppTheme.display(26, color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                      if (confirmedByAi)
                        TagChip(
                          label: context.tr('Confirmed by AI', 'Disahkan AI'),
                          color: AppTheme.success,
                          filled: true,
                          icon: Icons.verified_rounded,
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    context.tr(quizStyle.descEn, quizStyle.descMs),
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 13,
                      height: 1.45,
                    ),
                  ),
                  if (activeScan != null) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: PlatformScanImage(
                              imagePath: activeScan.imagePath,
                              width: 44,
                              height: 44,
                              fit: BoxFit.cover,
                              fallback: Container(
                                width: 44,
                                height: 44,
                                color: Colors.white24,
                                child: const Icon(
                                  Icons.face,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  context.tr(
                                    'AI Scan: ${SkinTypeStyle.of(activeScan.skinType).en} (${activeScan.confidence.toStringAsFixed(1)}%)',
                                    'Imbasan AI: ${SkinTypeStyle.of(activeScan.skinType).ms} (${activeScan.confidence.toStringAsFixed(1)}%)',
                                  ),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13,
                                  ),
                                ),
                                Text(
                                  confirmedByAi
                                      ? context.tr(
                                          'Matches your Skin Quiz result!',
                                          'Sepadan dengan keputusan Kuiz Kulit anda!',
                                        )
                                      : context.tr(
                                          'Stored separately alongside your Quiz profile.',
                                          'Disimpan berasingan bersama profil Kuiz anda.',
                                        ),
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // CONCERNS & SENSITIVITY METER
          FadeSlideIn(
            index: 1,
            child: SoftCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr(
                      'Concerns & Sensitivity',
                      'Fokus Masalah & Sensitiviti',
                    ),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: concerns
                        .map(
                          (c) => TagChip(
                            label: QuestionnaireData.translateConcern(
                              c,
                              context.isMalay,
                            ),
                            color: AppTheme.plum,
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    context.tr('Sensitivity Meter', 'Tahap Sensitiviti'),
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.muted,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _buildSensitivityMeter(context, sensitivity),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // CURRENT SHELF ROUTINE
          FadeSlideIn(
            index: 2,
            child: SoftCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr(
                      'Current Basic Shelf',
                      'Rutin Asas Sedia Ada',
                    ),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ...routine.entries.map((e) {
                    final using = e.value?.toString() == 'Yes';
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppTheme.cream,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            using
                                ? Icons.check_circle_rounded
                                : Icons.radio_button_unchecked,
                            size: 20,
                            color: using ? AppTheme.success : AppTheme.muted,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              e.key,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                          ),
                          TagChip(
                            label: _translateValue(context, e.value),
                            color: using ? AppTheme.success : AppTheme.muted,
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // PREFERENCES & LIFESTYLE
          FadeSlideIn(
            index: 3,
            child: SoftCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr(
                      'Shopping & Sun Lifestyle',
                      'Pilihan Belian & Gaya Hidup',
                    ),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _infoRow(
                    Icons.shopping_bag_outlined,
                    context.tr('Target Categories', 'Kategori Pilihan'),
                    _translateValue(context, answers['productCategories']),
                  ),
                  _infoRow(
                    Icons.payments_outlined,
                    context.tr('Budget per Product', 'Bajet Setiap Produk'),
                    _translateValue(context, answers['budget']),
                  ),
                  if (answers['avoidIngredients'] is List &&
                      (answers['avoidIngredients'] as List).isNotEmpty)
                    _infoRow(
                      Icons.block_rounded,
                      context.tr('Avoided Triggers', 'Ramuan Dielakkan'),
                      _translateValue(context, answers['avoidIngredients']),
                    ),
                  _infoRow(
                    Icons.wb_sunny_outlined,
                    context.tr('Outdoor Exposure', 'Pendedahan Cahaya Luar'),
                    _translateValue(context, answers['outdoorExposure']),
                  ),
                  _infoRow(
                    Icons.shield_outlined,
                    context.tr('Sunscreen Habit', 'Kekerapan Sunscreen'),
                    _translateValue(context, answers['sunscreenOutdoorUse']),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          if (bundle.guest != null || bundle.boothStats.totalSessions > 0) ...[
            FadeSlideIn(
              index: 4,
              child: SoftCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr(
                        'Guest Age-Safety & Booth Insights',
                        'Keselamatan Umur & Statistik Pameran',
                      ),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (bundle.guest != null) ...[
                      _infoRow(
                        Icons.person_outline_rounded,
                        context.tr('Guest Nickname', 'Nama Panggilan Tetamu'),
                        bundle.guest!.nickname,
                      ),
                      _infoRow(
                        Icons.cake_outlined,
                        context.tr('Age Group', 'Kumpulan Umur'),
                        bundle.guest!.ageLabel(context.isMalay),
                      ),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppTheme.plum.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          bundle.guest!.ageGuidance(context.isMalay),
                          style: const TextStyle(
                            fontSize: 12.2,
                            color: AppTheme.ink,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                    if (bundle.boothStats.totalSessions > 0) ...[
                      const Divider(height: 22),
                      Text(
                        context.tr(
                          'Anonymous Booth Sessions: ${bundle.boothStats.totalSessions} (zero personal data stored)',
                          'Sesi Pameran Tanpa Nama: ${bundle.boothStats.totalSessions} (tiada data peribadi disimpan)',
                        ),
                        style: const TextStyle(
                          fontSize: 12.2,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.muted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],

          FadeSlideIn(
            index: 5,
            child: _buildSettingsCard(context, bundle.analyticsOptIn),
          ),
        ],
      ),
    );
  }

  Widget _buildSensitivityMeter(BuildContext context, String sensitivity) {
    final level = sensitivity == 'Often'
        ? 3
        : (sensitivity == 'Sometimes' ? 2 : 1);
    final activeColor = level == 3
        ? AppTheme.danger
        : (level == 2 ? AppTheme.warning : AppTheme.success);
    final labels = [
      context.tr('Low (Resilient)', 'Rendah'),
      context.tr('Moderate', 'Sederhana'),
      context.tr('High (Reactive)', 'Tinggi'),
    ];

    return Column(
      children: [
        Row(
          children: List.generate(3, (i) {
            final active = i < level;
            return Expanded(
              child: Container(
                height: 8,
                margin: EdgeInsets.only(right: i == 2 ? 0 : 6),
                decoration: BoxDecoration(
                  color: active ? activeColor : AppTheme.sand,
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(3, (i) {
            final current = (i + 1) == level;
            return Text(
              labels[i],
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: current ? FontWeight.w800 : FontWeight.w500,
                color: current ? activeColor : AppTheme.muted,
              ),
            );
          }),
        ),
      ],
    );
  }

  Widget _infoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppTheme.plum),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(fontSize: 11.5, color: AppTheme.muted),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSettingsCard(BuildContext context, bool analyticsOptIn) {
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.tr('Settings & Data', 'Tetapan & Data'),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(Icons.translate_rounded, size: 20, color: AppTheme.plum),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  context.tr('App Language', 'Bahasa Aplikasi'),
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
              ),
              const LanguageToggle(),
            ],
          ),
          const Divider(height: 22),
          Row(
            children: [
              const Icon(
                Icons.verified_user_outlined,
                size: 20,
                color: AppTheme.success,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr(
                        'Anonymous Research Stats (PDPA)',
                        'Statistik Kajian Tanpa Nama (PDPA)',
                      ),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                    Text(
                      context.tr(
                        'Opt-in only · Zero photo or name shared',
                        'Opt-in sahaja · Tiada gambar atau nama dikongsi',
                      ),
                      style: const TextStyle(
                        fontSize: 11.2,
                        color: AppTheme.muted,
                      ),
                    ),
                  ],
                ),
              ),
              Switch.adaptive(
                value: analyticsOptIn,
                activeThumbColor: AppTheme.plum,
                onChanged: (v) async {
                  await SupabaseAnalyticsService.saveConsent(v);
                  if (!mounted) return;
                  _refreshProfile();
                },
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => PdpaPrivacySheet.show(context),
              icon: const Icon(Icons.policy_outlined, size: 18),
              label: Text(
                context.tr(
                  'Privacy Policy & Legal Notice (PDPA 2010)',
                  'Polisi Privasi & Notis Undang-Undang (PDPA 2010)',
                ),
              ),
            ),
          ),
          if (widget.onRetakeQuiz != null) ...[
            const Divider(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => SkinPassportScreen(
                        onStartQuiz: widget.onRetakeQuiz,
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.qr_code_2_rounded, size: 18),
                label: Text(
                  context.tr(
                    'Open QR Digital Skin Passport',
                    'Buka Pasport Kulit Digital QR',
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () async {
                  final current = await GuestProfileStorage.load();
                  if (!context.mounted) return;
                  final updated = await GuestSetupSheet.show(
                    context,
                    initialProfile: current,
                  );
                  if (updated != null && mounted) _refreshProfile();
                },
                icon: const Icon(Icons.badge_outlined, size: 18),
                label: Text(
                  context.tr(
                    'Edit Guest Nickname & Age Group',
                    'Ubah Nama Panggilan & Kumpulan Umur',
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: widget.onRetakeQuiz,
                icon: const Icon(Icons.quiz_outlined, size: 18),
                label: Text(
                  context.tr('Retake Skin Quiz', 'Jawab Semula Kuiz Kulit'),
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: TextButton.icon(
              onPressed: _confirmResetAllData,
              icon: const Icon(
                Icons.delete_sweep_outlined,
                color: AppTheme.danger,
                size: 19,
              ),
              label: Text(
                context.tr('Reset All App Data', 'Padam Semua Data Aplikasi'),
                style: const TextStyle(color: AppTheme.danger),
              ),
            ),
          ),
          const Divider(height: 22),
          Text(
            context.tr(
              'SkinAI v2 · Workshop II Academic System\nAI-Based Skincare Product Recommendation System with Ingredient Analysis & Product Comparison.',
              'SkinAI v2 · Sistem Akademik Workshop II\nSistem Cadangan Produk Penjagaan Kulit Berasaskan AI dengan Analisis Ramuan & Perbandingan Produk.',
            ),
            style: const TextStyle(
              fontSize: 11.5,
              color: AppTheme.muted,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileBundle {
  final GuestProfile? guest;
  final BoothStats boothStats;
  final Map<String, dynamic>? answers;
  final List<ScanRecord> scans;
  final String? selectedScanKey;
  final bool analyticsOptIn;

  const _ProfileBundle({
    required this.guest,
    required this.boothStats,
    required this.answers,
    required this.scans,
    required this.selectedScanKey,
    this.analyticsOptIn = false,
  });
}
