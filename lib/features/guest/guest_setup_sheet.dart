import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/l10n/app_language.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';
import '../../services/guest_profile_storage.dart';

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
  late final TextEditingController _nameController;
  late String _selectedAgeGroup;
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
    if (!mounted) return;
    Navigator.of(context).pop(profile);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      margin: const EdgeInsets.only(top: 40),
      padding: EdgeInsets.fromLTRB(22, 16, 22, 22 + bottomInset),
      decoration: const BoxDecoration(
        color: AppTheme.cream,
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: AppTheme.divider,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    gradient: AppTheme.heroGradient,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.waving_hand_rounded,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr(
                          'Quick 5-Second Profile',
                          'Profil Pantas 5 Saat',
                        ),
                        style: AppTheme.display(22, color: AppTheme.plum),
                      ),
                      Text(
                        context.tr(
                          'No login or password — stored privately on your device.',
                          'Tiada log masuk — disimpan secara peribadi di peranti sahaja.',
                        ),
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Text(
              context.tr('Your Nickname (optional)', 'Nama Panggilan (pilihan)'),
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: AppTheme.ink,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                hintText: context.tr(
                  'e.g. Aina, Alex, Sarah...',
                  'cth. Aina, Amir, Sarah...',
                ),
                prefixIcon: const Icon(
                  Icons.person_outline_rounded,
                  color: AppTheme.plum,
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
                fontWeight: FontWeight.w800,
                color: AppTheme.ink,
              ),
            ),
            const SizedBox(height: 10),
            ...GuestProfileStorage.ageGroups.map((g) {
              final selected = _selectedAgeGroup == g.id;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _selectedAgeGroup = g.id);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: selected
                          ? AppTheme.plum.withValues(alpha: 0.08)
                          : Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: selected ? AppTheme.plum : AppTheme.divider,
                        width: selected ? 1.8 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: selected ? AppTheme.plum : Colors.transparent,
                            border: Border.all(
                              color: selected ? AppTheme.plum : AppTheme.muted,
                              width: 1.8,
                            ),
                          ),
                          child: selected
                              ? const Icon(
                                  Icons.check,
                                  size: 15,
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
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                  color: selected ? AppTheme.plum : AppTheme.ink,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                context.tr(g.descEn, g.descMs),
                                style: const TextStyle(
                                  fontSize: 11.8,
                                  color: AppTheme.muted,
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
            const SizedBox(height: 12),
            GradientButton(
              label: context.tr(
                'Continue to SkinAI →',
                'Teruskan ke SkinAI →',
              ),
              loading: _saving,
              onPressed: _save,
            ),
            if (widget.canDismiss) ...[
              const SizedBox(height: 8),
              Center(
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(context.tr('Maybe later', 'Nanti dahulu')),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
