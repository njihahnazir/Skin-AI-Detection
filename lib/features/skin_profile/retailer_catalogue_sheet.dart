import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/l10n/app_language.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';
import '../../core/widgets/liquid_glass_shader.dart';
import '../../services/product_data_service.dart';

/// Module 2b: Replaceable Retailer Catalogue (B2B Commercialization Demo).
/// Lets skincare retailers or workshop panelists swap between the default
/// Watsons Malaysia catalogue (1,162 products), a built-in local partner demo
/// boutique (12 products), or paste their own custom JSON catalogue live.
class RetailerCatalogueSheet extends StatefulWidget {
  const RetailerCatalogueSheet({super.key});

  /// Returns `true` if the active catalogue changed.
  static Future<bool> show(BuildContext context) async {
    final res = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const RetailerCatalogueSheet(),
    );
    return res == true;
  }

  @override
  State<RetailerCatalogueSheet> createState() => _RetailerCatalogueSheetState();
}

class _RetailerCatalogueSheetState extends State<RetailerCatalogueSheet> {
  static const Color _ink = Color(0xFF142117);
  static const Color _muted = Color(0xFF4E6251);
  static const Color _pine = Color(0xFF1C3A23);
  static const Color _forest = Color(0xFF254D2E);

  final ProductDataService _service = ProductDataService();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _jsonController = TextEditingController();

  RetailerCatalogueInfo? _info;
  bool _loading = true;
  bool _importing = false;
  bool _showCustomForm = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadInfo();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _jsonController.dispose();
    super.dispose();
  }

  Future<void> _loadInfo() async {
    final info = await _service.getActiveCatalogueInfo();
    if (!mounted) return;
    setState(() {
      _info = info;
      _loading = false;
    });
  }

  Future<void> _selectWatsons() async {
    HapticFeedback.selectionClick();
    await ProductDataService.useWatsonsDefault();
    if (!mounted) return;
    Navigator.pop(context, true);
  }

  Future<void> _selectPartnerDemo() async {
    HapticFeedback.selectionClick();
    await ProductDataService.usePartnerDemo();
    if (!mounted) return;
    Navigator.pop(context, true);
  }

  Future<void> _importCustom() async {
    setState(() {
      _importing = true;
      _error = null;
    });
    try {
      final count = await _service.importCustomJson(
        _jsonController.text,
        retailerName: _nameController.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr(
              'Loaded $count products from custom retailer JSON.',
              'Berjaya muat $count produk daripada JSON peruncit tersuai.',
            ),
          ),
        ),
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _importing = false;
        _error = e.toString().replaceFirst('FormatException: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final info = _info;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        child: BackdropFilter(
          filter: LiquidGlassShaderEngine.buildBackdropFilter(
            blurSigma: 28,
            radius: 30,
          ),
          child: Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.88,
            ),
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
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: _pine.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                context.tr(
                                  'B2B Catalogue Mode',
                                  'Mod Katalog Peruncit (B2B)',
                                ),
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: _forest,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                context.tr(
                                  'Replaceable Catalogue',
                                  'Katalog Boleh Tukar',
                                ),
                                style: AppTheme.editorial(24, color: _ink),
                              ),
                            ],
                          ),
                        ),
                        GlassCircleButton(
                          icon: Icons.close_rounded,
                          size: 36,
                          onTap: () => Navigator.pop(context, false),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      context.tr(
                        'Skin Atelier is catalogue-driven. Retailers or local skincare brands can swap in their own product JSON without rebuilding the recommendation or INCI engine.',
                        'Skin Atelier dipacu katalog. Mana-mana peruncit atau jenama lokal boleh memuat masuk katalog produk JSON sendiri tanpa membina semula enjin AI atau analisis INCI.',
                      ),
                      style: const TextStyle(
                        fontSize: 12.6,
                        color: _muted,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 16),

                    if (_loading)
                      const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: CircularProgressIndicator(),
                        ),
                      )
                    else ...[
                      // Option 1: Watsons Malaysia (Default Catalogue)
                      _catalogueOptionCard(
                        title: 'Watsons Malaysia',
                        subtitle: context.tr(
                          '1,162 facial products · Default retail dataset',
                          '1,162 produk muka · Set data runcit asal',
                        ),
                        icon: Icons.storefront_rounded,
                        selected:
                            info?.sourceKey == ProductDataService.sourceWatsons,
                        onTap: _selectWatsons,
                      ),
                      const SizedBox(height: 10),

                      // Option 2: Built-in B2B Partner Demo (12 Malaysian local items)
                      _catalogueOptionCard(
                        title: 'Clean Botanical Boutique MY (Demo)',
                        subtitle: context.tr(
                          '12 local skincare products · Instant B2B switch demo',
                          '12 produk skincare lokal · Demo tukar katalog B2B segera',
                        ),
                        icon: Icons.spa_outlined,
                        selected: info?.sourceKey ==
                            ProductDataService.sourcePartnerDemo,
                        onTap: _selectPartnerDemo,
                      ),
                      const SizedBox(height: 10),

                      // Option 3: Custom Retailer JSON Import
                      _catalogueOptionCard(
                        title: context.tr(
                          'Custom Retailer JSON',
                          'Import JSON Peruncit Tersuai',
                        ),
                        subtitle: info?.sourceKey ==
                                ProductDataService.sourceCustom
                            ? '${info!.retailerName} (${info.productCount} ${context.tr('products', 'produk')})'
                            : context.tr(
                                'Paste any store JSON catalogue to test live',
                                'Tampal mana-mana katalog JSON kedai untuk uji terus',
                              ),
                        icon: Icons.code_rounded,
                        selected:
                            info?.sourceKey == ProductDataService.sourceCustom,
                        onTap: () =>
                            setState(() => _showCustomForm = !_showCustomForm),
                      ),

                      if (_showCustomForm) ...[
                        const SizedBox(height: 14),
                        LiquidGlassBox(
                          radius: 22,
                          blurSigma: 20,
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      context.tr(
                                        'Paste JSON Catalogue',
                                        'Tampal Katalog JSON',
                                      ),
                                      style: const TextStyle(
                                        fontSize: 13.4,
                                        fontWeight: FontWeight.w700,
                                        color: _ink,
                                      ),
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: () {
                                      setState(() {
                                        _nameController.text =
                                            'My Skincare Store';
                                        _jsonController.text =
                                            ProductDataService
                                                .sampleCustomJsonTemplate;
                                        _error = null;
                                      });
                                    },
                                    child: Text(
                                      context.tr(
                                        'Load Template',
                                        'Muat Templat',
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              TextField(
                                controller: _nameController,
                                decoration: InputDecoration(
                                  hintText: context.tr(
                                    'Store / Brand Name (optional)',
                                    'Nama Kedai / Jenama (pilihan)',
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              TextField(
                                controller: _jsonController,
                                minLines: 5,
                                maxLines: 8,
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 11.5,
                                  color: _ink,
                                ),
                                decoration: InputDecoration(
                                  hintText:
                                      '{"retailer": "...", "products": [...]}',
                                ),
                              ),
                              if (_error != null) ...[
                                const SizedBox(height: 8),
                                Text(
                                  _error!,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.danger,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 12),
                              Pressable(
                                onTap: _importing ? null : _importCustom,
                                child: Container(
                                  height: 46,
                                  width: double.infinity,
                                  decoration: BoxDecoration(
                                    color: _pine,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  alignment: Alignment.center,
                                  child: _importing
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : Text(
                                          context.tr(
                                            'Apply Custom Catalogue',
                                            'Guna Katalog Tersuai',
                                          ),
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13.5,
                                          ),
                                        ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _catalogueOptionCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Pressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected
              ? _pine.withValues(alpha: 0.10)
              : Colors.white.withValues(alpha: 0.64),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected
                ? _pine.withValues(alpha: 0.55)
                : Colors.white.withValues(alpha: 0.88),
            width: selected ? 1.5 : 1.1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? _pine : Colors.white.withValues(alpha: 0.82),
              ),
              child: Icon(
                icon,
                size: 19,
                color: selected ? Colors.white : _forest,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 13.8,
                      fontWeight: FontWeight.w700,
                      color: _ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 11.8,
                      color: _muted,
                    ),
                  ),
                ],
              ),
            ),
            if (selected)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: _pine,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  context.tr('Active', 'Aktif'),
                  style: const TextStyle(
                    fontSize: 10.8,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              )
            else
              const Icon(Icons.chevron_right_rounded, color: _muted, size: 20),
          ],
        ),
      ),
    );
  }
}
