import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/l10n/app_language.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';
import '../../core/widgets/liquid_glass_shader.dart';
import '../../services/guest_profile_storage.dart';
import '../../services/supabase_analytics_service.dart';
import '../privacy/pdpa_privacy_sheet.dart';

/// 5-second zero-login Guest Profile setup (Nickname + Age Group) for
/// age-safe ingredient filtering and exhibition kiosk personalization.
class GuestSetupSheet extends StatefulWidget {
  final GuestProfile? initialProfile;
  final bool canDismiss;

  const GuestSetupSheet({
    super.key,
    this.initialProfile,
    this.canDismiss = true,
  });

  static Future<GuestProfile?> show(
    BuildContext context, {
    GuestProfile? initialProfile,
    bool canDismiss = true,
  }) {
    return showModalBottomSheet<GuestProfile>(
      context: context,
      isScrollControlled: true,
      isDismissible: canDismiss,
      enableDrag: canDismiss,
      backgroundColor: Colors.transparent,
      builder: (ctx) => GuestSetupSheet(
        initialProfile: initialProfile,
        canDismiss: canDismiss,
      ),
    );
  }

  @override
  State<GuestSetupSheet> createState() => _GuestSetupSheetState();
}

class _GuestSetupSheetState extends State<GuestSetupSheet> {
  static const Color _inkDark = Color(0xFF142117);
  static const Color _mutedOlive = Color(0xFF4E6251);
  static const Color _emeraldBtn = Color(0xFF1C3A23);

  late final TextEditingController _nameController;
  late String _selectedAgeGroup;
  bool _analyticsOptIn = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: widget.initialProfile?.nickname == 'Guest'
          ? ''
          : (widget.initialProfile?.nickname ?? ''),
    );
    _selectedAgeGroup = widget.initialProfile?.ageGroup ?? '18_25';
    _loadConsent();
  }

  Future<void> _loadConsent() async {
    final consent = await SupabaseAnalyticsService.loadConsent();
    if (mounted) setState(() => _analyticsOptIn = consent);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    HapticFeedback.mediumImpact();
    final profile = await GuestProfileStorage.save(
      nickname: _nameController.text,
      ageGroup: _selectedAgeGroup,
    );
    await SupabaseAnalyticsService.saveConsent(_analyticsOptIn);
    if (!mounted) return;
    Navigator.of(context).pop(profile);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: const EdgeInsets.only(top: 40),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        child: BackdropFilter(
          filter: LiquidGlassShaderEngine.buildBackdropFilter(
            blurSigma: 28,
            radius: 30,
          ),
          child: Container(
            padding: EdgeInsets.fromLTRB(22, 14, 22, 22 + bottomInset),
            decoration: BoxDecoration(
              color: const Color(0xEBF7F6F0),
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(30)),
              border: Border(
                top: BorderSide(
                  color: Colors.white.withValues(alpha: 0.92),
                  width: 1.4,
                ),
              ),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: _inkDark.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.tr(
                                'Quick 5-Second Profile',
                                'Profil Pantas 5 Saat',
                              ),
                              style: AppTheme.editorial(24, color: _inkDark),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              context.tr(
                                'No login or password. Stored privately on this device.',
                                'Tiada log masuk. Disimpan secara peribadi di peranti sahaja.',
                              ),
                              style: const TextStyle(
                                fontSize: 12.4,
                                color: _mutedOlive,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (widget.canDismiss) ...[
                        const SizedBox(width: 8),
                        GlassCircleButton(
                          icon: Icons.close_rounded,
                          size: 34,
                          tooltip: context.tr('Close', 'Tutup'),
                          onTap: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 20),
                  Text(
                    context.tr(
                      'Your Nickname (optional)',
                      'Nama Panggilan (pilihan)',
                    ),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: _inkDark,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _nameController,
                    textCapitalization: TextCapitalization.words,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: _inkDark,
                    ),
                    decoration: InputDecoration(
                      hintText: context.tr(
                        'e.g. Aina, Alex, Sarah...',
                        'cth. Aina, Amir, Sarah...',
                      ),
                      filled: true,
                      fillColor: Colors.white.withValues(alpha: 0.84),
                      prefixIcon: const Icon(
                        Icons.person_outline_rounded,
                        color: _emeraldBtn,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(18),
                        borderSide: BorderSide(
                          color: Colors.white.withValues(alpha: 0.94),
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(18),
                        borderSide: BorderSide(
                          color: Colors.white.withValues(alpha: 0.94),
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(18),
                        borderSide: const BorderSide(
                          color: _emeraldBtn,
                          width: 1.4,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    context.tr(
                      'Select Age Group (for Age-Safe Ingredients)',
                      'Pilih Kumpulan Umur (Untuk Keselamatan Bahan Aktif)',
                    ),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: _inkDark,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ...GuestProfileStorage.ageGroups.map((g) {
                    final selected = _selectedAgeGroup == g.id;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Pressable(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() => _selectedAgeGroup = g.id);
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: selected
                                ? _emeraldBtn.withValues(alpha: 0.08)
                                : Colors.white.withValues(alpha: 0.78),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: selected
                                  ? _emeraldBtn
                                  : Colors.white.withValues(alpha: 0.94),
                              width: selected ? 1.6 : 1.1,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 22,
                                height: 22,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: selected
                                      ? _emeraldBtn
                                      : Colors.transparent,
                                  border: Border.all(
                                    color:
                                        selected ? _emeraldBtn : _mutedOlive,
                                    width: 1.7,
                                  ),
                                ),
                                child: selected
                                    ? const Icon(
                                        Icons.check_rounded,
                                        size: 14,
                                        color: Colors.white,
                                      )
                                    : null,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      context.tr(g.en, g.ms),
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13.8,
                                        color: selected
                                            ? _emeraldBtn
                                            : _inkDark,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      context.tr(g.descEn, g.descMs),
                                      style: const TextStyle(
                                        fontSize: 11.8,
                                        color: _mutedOlive,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                  const SizedBox(height: 8),

                  // PDPA 2010 OPT-IN CONSENT CARD (DEFAULT FALSE)
                  Container(
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.78),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.94),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        InkWell(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _analyticsOptIn = !_analyticsOptIn);
                          },
                          borderRadius: BorderRadius.circular(10),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: 24,
                                height: 24,
                                child: Checkbox(
                                  value: _analyticsOptIn,
                                  activeColor: _emeraldBtn,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                  onChanged: (v) => setState(
                                    () => _analyticsOptIn = v ?? false,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  context.tr(
                                    'Optional (PDPA 2010): Help improve Skin Atelier by sharing anonymous skin-type & age-range stats (zero name, zero face photo uploaded).',
                                    'Pilihan (PDPA 2010): Bantu tambah baik Skin Atelier dengan kongsi statistik jenis kulit & umur tanpa nama (tiada nama atau gambar muka dihantar).',
                                  ),
                                  style: const TextStyle(
                                    fontSize: 11.8,
                                    color: _inkDark,
                                    height: 1.4,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 6),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            onPressed: () => PdpaPrivacySheet.show(context),
                            icon: const Icon(
                              Icons.verified_user_outlined,
                              size: 15,
                              color: _emeraldBtn,
                            ),
                            label: Text(
                              context.tr(
                                'Read Privacy Policy (PDPA 2010)',
                                'Baca Polisi Privasi (PDPA 2010)',
                              ),
                              style: const TextStyle(
                                fontSize: 11.6,
                                fontWeight: FontWeight.w700,
                                color: _emeraldBtn,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // PILL CTA BUTTON
                  Pressable(
                    onTap: _saving ? null : _save,
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 180),
                      opacity: _saving ? 0.6 : 1,
                      child: Container(
                        height: 52,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: _emeraldBtn,
                          borderRadius: BorderRadius.circular(999),
                          boxShadow: AppTheme.glowShadow,
                        ),
                        alignment: Alignment.center,
                        child: _saving
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: Colors.white,
                                ),
                              )
                            : Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    context.tr(
                                      'Continue to Skin Atelier',
                                      'Teruskan ke Skin Atelier',
                                    ),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 14.2,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(width: 7),
                                  const Icon(
                                    Icons.arrow_forward_rounded,
                                    size: 17,
                                    color: Colors.white,
                                  ),
                                ],
                              ),
                      ),
                    ),
                  ),
                  if (widget.canDismiss) ...[
                    const SizedBox(height: 6),
                    Center(
                      child: TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: Text(
                          context.tr('Maybe later', 'Nanti dahulu'),
                          style: const TextStyle(
                            color: _mutedOlive,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
