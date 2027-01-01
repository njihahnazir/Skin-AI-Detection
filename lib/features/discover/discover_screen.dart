import 'package:flutter/material.dart';

import '../../core/l10n/app_language.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';
import '../../core/widgets/platform_scan_image.dart';
import '../../models/product.dart';
import '../../services/ingredient_analyzer.dart';
import '../../services/product_data_service.dart';
import '../../services/product_search_helper.dart';
import '../../services/questionnaire_storage.dart';
import '../../services/recommendation_service.dart';
import '../../services/scan_history_storage.dart';
import '../assistant/skin_assistant_sheet.dart';
import '../compare/compare_screen.dart';
import '../ingredients/ingredient_analysis_screen.dart';
import '../product/product_detail_screen.dart';

class DiscoverScreen extends StatefulWidget {
  final VoidCallback onQuestionnaireTap;

  const DiscoverScreen({super.key, required this.onQuestionnaireTap});

  @override
  State<DiscoverScreen> createState() => DiscoverScreenState();
}

class DiscoverScreenState extends State<DiscoverScreen> {
  Future<_DiscoverData>? _dataFuture;

  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _selectedCategory = 'All';
  String _selectedBrand = 'All';
  String _sortBy = 'match'; // match | price_asc | price_desc | suitability
  bool _browseAllCatalogue = false;

  static const Color _pine = Color(0xFF1C3A23);
  static const Color _inkDeep = Color(0xFF142117);
  static const Color _mutedOlive = Color(0xFF4E6251);

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  final List<Product> _compareList = [];

  static const List<String> _categories = [
    'All',
    'Cleanser',
    'Toner',
    'Serum',
    'Moisturiser',
    'Sunscreen',
    'Mask',
    'Makeup Remover',
  ];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  void _loadData() {
    _dataFuture = _fetchData();
  }

  Future<void> refresh() async {
    setState(_loadData);
    await _dataFuture;
  }

  Future<_DiscoverData> _fetchData() async {
    final catalogService = ProductDataService();
    final products = await catalogService.loadProducts();
    final catalogueInfo = await catalogService.getActiveCatalogueInfo();
    final answers = await QuestionnaireStorage.loadAnswers();

    final scanStorage = ScanHistoryStorage();
    final scans = await scanStorage.getScans();
    final selectedKey = await scanStorage.getSelectedScanKey();

    ScanRecord? selectedScan;
    if (selectedKey != null) {
      for (final scan in scans) {
        if (scanStorage.scanKey(scan) == selectedKey) {
          selectedScan = scan;
          break;
        }
      }
      if (selectedScan == null) {
        await scanStorage.clearSelectedScan();
      }
    }

    // Score full facial catalogue without category/budget hard filters for "Browse All"
    final relaxedAnswers = answers == null
        ? <String, dynamic>{}
        : <String, dynamic>{
            ...answers,
            'productCategories': <String>[],
            'budget': 'Not sure',
          };

    final scoredAll = RecommendationService.recommendProducts(
      products: products,
      answers: relaxedAnswers,
      aiSkinType: selectedScan?.skinType,
      aiConfidence: selectedScan?.confidence,
      visualConcerns: selectedScan?.visualCues?.detectedConcerns ?? const [],
    );

    if (answers == null) {
      return _DiscoverData(
        allScoredProducts: scoredAll,
        recommendations: const [],
        hasQuestionnaire: false,
        selectedScan: selectedScan,
        answers: null,
        retailerName: catalogueInfo.retailerName,
      );
    }

    final recommendations = RecommendationService.recommendProducts(
      products: products,
      answers: answers,
      aiSkinType: selectedScan?.skinType,
      aiConfidence: selectedScan?.confidence,
      visualConcerns: selectedScan?.visualCues?.detectedConcerns ?? const [],
    );

    return _DiscoverData(
      allScoredProducts: scoredAll,
      recommendations: recommendations,
      hasQuestionnaire: true,
      selectedScan: selectedScan,
      answers: answers,
      retailerName: catalogueInfo.retailerName,
    );
  }

  void _toggleCompare(Product product) {
    final existingIdx = _compareList.indexWhere((p) => p.id == product.id);
    if (existingIdx >= 0) {
      setState(() => _compareList.removeAt(existingIdx));
      return;
    }

    // Enforce fair Same-Category Comparison (e.g. Toner vs Toner, Cleanser vs Cleanser)
    if (_compareList.isNotEmpty &&
        !CompareScreen.sameCompareCategory(_compareList.first, product)) {
      final activeCat =
          CompareScreen.normalizeCompareCategory(_compareList.first);
      final newCat = CompareScreen.normalizeCompareCategory(product);
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr(
              'Compare same-category products only (currently: $activeCat). Switch to $newCat?',
              'Bandingkan produk dalam kategori sama sahaja (semasa: $activeCat). Tukar ke $newCat?',
            ),
          ),
          action: SnackBarAction(
            label: context.tr('Switch', 'Tukar'),
            textColor: const Color(0xFFD8F3D0),
            onPressed: () {
              setState(() {
                _compareList
                  ..clear()
                  ..add(product);
                if (_categories.contains(newCat)) {
                  _selectedCategory = newCat;
                }
              });
            },
          ),
        ),
      );
      return;
    }

    if (_compareList.length >= 3) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr(
              'You can compare up to 3 products at once.',
              'Anda boleh membandingkan maksimum 3 produk serentak.',
            ),
          ),
        ),
      );
      return;
    }
    setState(() => _compareList.add(product));
  }

  bool _matchesCategoryFilter(Product p, String category) {
    if (category == 'All') return true;
    final norm = category.toLowerCase();
    final all = [p.category, ...p.categories].map((c) => c.toLowerCase());
    return all.any((c) {
      if (norm == 'moisturiser') {
        return c.contains('moisturiser') || c.contains('moisturizer');
      }
      return c.contains(norm);
    });
  }

  List<Product> _applyCategoryAndBrandOnly(
    List<Product> source, {
    String? skinType,
    String? sensitivity,
  }) {
    var list = source.where((p) {
      if (!_matchesCategoryFilter(p, _selectedCategory)) return false;
      if (_selectedBrand != 'All' &&
          p.brand.toUpperCase() != _selectedBrand.toUpperCase()) {
        return false;
      }
      return true;
    }).toList();

    switch (_sortBy) {
      case 'price_asc':
        list.sort(
          (a, b) => (a.priceRM ?? 999999).compareTo(b.priceRM ?? 999999),
        );
        break;
      case 'price_desc':
        list.sort((a, b) => (b.priceRM ?? -1).compareTo(a.priceRM ?? -1));
        break;
      case 'suitability':
        list.sort((a, b) {
          final sa = IngredientAnalyzer.analyze(
            a,
            skinType: skinType,
            sensitivity: sensitivity,
          ).suitabilityScore;
          final sb = IngredientAnalyzer.analyze(
            b,
            skinType: skinType,
            sensitivity: sensitivity,
          ).suitabilityScore;
          return sb.compareTo(sa);
        });
        break;
      case 'match':
      default:
        break;
    }
    return list;
  }

  String _categoryLabel(BuildContext context, String cat) {
    switch (cat) {
      case 'All':
        return context.tr('All', 'Semua');
      case 'Cleanser':
        return context.tr('Cleanser', 'Pencuci');
      case 'Toner':
        return context.tr('Toner', 'Toner');
      case 'Serum':
        return context.tr('Serum', 'Serum');
      case 'Moisturiser':
        return context.tr('Moisturiser', 'Pelembap');
      case 'Sunscreen':
        return context.tr('Sunscreen', 'Pelindung UV');
      case 'Mask':
        return context.tr('Mask', 'Topeng Muka');
      case 'Makeup Remover':
        return context.tr('Remover', 'Pencuci Solekan');
      default:
        return cat;
    }
  }

  Widget _buildHeader(
    BuildContext context, {
    int? totalCount,
    String retailerName = 'Watsons Malaysia',
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr('Discover', 'Teroka'),
                style: AppTheme.editorial(26, color: _inkDeep),
              ),
              if (totalCount != null) ...[
                const SizedBox(height: 2),
                Text(
                  context.tr(
                    '$totalCount $retailerName products',
                    '$totalCount produk $retailerName',
                  ),
                  style: const TextStyle(
                    fontSize: 12.2,
                    fontWeight: FontWeight.w500,
                    color: _mutedOlive,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 10),
        const LanguageToggle(),
      ],
    );
  }

  Widget _filterPill({
    required String label,
    required bool active,
    required VoidCallback onTap,
    bool compact = false,
  }) {
    return Pressable(
      onTap: onTap,
      child: active
          ? Container(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 12 : 15,
                vertical: compact ? 6 : 8,
              ),
              decoration: BoxDecoration(
                color: _pine,
                borderRadius: BorderRadius.circular(999),
              ),
              alignment: Alignment.center,
              child: Text(
                label,
                style: TextStyle(
                  fontSize: compact ? 11.4 : 12.2,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            )
          : LiquidGlassBox(
              radius: 999,
              blurSigma: 22,
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 12 : 15,
                vertical: compact ? 6 : 8,
              ),
              child: Center(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: compact ? 11.4 : 12.2,
                    fontWeight: FontWeight.w600,
                    color: _inkDeep,
                  ),
                ),
              ),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: VerdiktAuraBackdrop(
        child: SafeArea(
          bottom: false,
          child: FutureBuilder<_DiscoverData>(
            future: _dataFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: CircularProgressIndicator(color: _pine),
                );
              }

              if (snapshot.hasError) {
                return EmptyState(
                  icon: Icons.error_outline,
                  title: context.tr(
                    'Unable to Load Products',
                    'Gagal Memuatkan Produk',
                  ),
                  message: snapshot.error.toString(),
                  actionLabel: context.tr('Try Again', 'Cuba Lagi'),
                  onAction: refresh,
                );
              }

              final data = snapshot.data;
              if (data == null) {
                return EmptyState(
                  icon: Icons.shopping_bag_outlined,
                  title: context.tr(
                    'Catalogue Unavailable',
                    'Katalog Tidak Tersedia',
                  ),
                  message: context.tr(
                    'Unable to read product catalogue.',
                    'Tidak dapat membaca katalog produk.',
                  ),
                );
              }

              if (!data.hasQuestionnaire && !_browseAllCatalogue) {
                return ListView(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 124),
                  children: [
                    _buildHeader(
                      context,
                      totalCount: data.allScoredProducts.length,
                    ),
                    const SizedBox(height: 36),
                    LiquidGlassBox(
                      radius: 28,
                      blurSigma: 28,
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 72,
                            height: 72,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white.withValues(alpha: 0.72),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.92),
                              ),
                            ),
                            child: const Icon(
                              Icons.auto_awesome,
                              size: 32,
                              color: _pine,
                            ),
                          ),
                          const SizedBox(height: 18),
                          Text(
                            context.tr(
                              'Personalise your matches',
                              'Peribadikan cadangan anda',
                            ),
                            textAlign: TextAlign.center,
                            style: AppTheme.editorial(25, color: _inkDeep),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            context.tr(
                              'Take the 2-minute skin quiz to rank products by skin type, ingredient suitability, and budget.',
                              'Jawab kuiz kulit 2 minit untuk menyusun produk mengikut jenis kulit, kesesuaian ramuan, dan bajet anda.',
                            ),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 13.2,
                              color: _mutedOlive,
                              height: 1.5,
                            ),
                          ),
                          const SizedBox(height: 22),
                          Pressable(
                            onTap: widget.onQuestionnaireTap,
                            child: Container(
                              height: 50,
                              decoration: BoxDecoration(
                                color: _pine,
                                borderRadius: BorderRadius.circular(999),
                                boxShadow: AppTheme.glowShadow,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(
                                    Icons.quiz_outlined,
                                    color: Colors.white,
                                    size: 18,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    context.tr(
                                      'Start skin quiz',
                                      'Mula kuiz kulit',
                                    ),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Pressable(
                            onTap: () =>
                                setState(() => _browseAllCatalogue = true),
                            child: LiquidGlassBox(
                              radius: 999,
                              blurSigma: 22,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(
                                    Icons.grid_view_rounded,
                                    size: 17,
                                    color: _pine,
                                  ),
                                  const SizedBox(width: 7),
                                  Text(
                                    context.tr(
                                      'Browse all ${data.allScoredProducts.length} products',
                                      'Lihat semua ${data.allScoredProducts.length} produk',
                                    ),
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: _inkDeep,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              }

              final skinType = data.answers?['skinType']?.toString();
              final sensitivity = data.answers?['sensitivity']?.toString();

              final useFull = !data.hasQuestionnaire || _browseAllCatalogue;
              final baseList =
                  useFull ? data.allScoredProducts : data.recommendations;
              final filteredBase = _applyCategoryAndBrandOnly(
                baseList,
                skinType: skinType,
                sensitivity: sensitivity,
              );
              final isSearching = _searchQuery.trim().isNotEmpty;
              final groupedSearch = isSearching
                  ? ProductSearchHelper.searchGrouped(
                      filteredBase,
                      _searchQuery,
                    )
                  : null;
              final visibleProducts = filteredBase;

              final topPick = (!useFull &&
                      _searchQuery.isEmpty &&
                      _selectedCategory == 'All' &&
                      _selectedBrand == 'All' &&
                      _sortBy == 'match' &&
                      visibleProducts.isNotEmpty)
                  ? visibleProducts.first
                  : null;

              // Build top brands list ordered by count for instant brand browsing
              final brandCounts = <String, int>{};
              for (final p in baseList) {
                final b = p.brand.trim().toUpperCase();
                if (b.isNotEmpty) {
                  brandCounts[b] = (brandCounts[b] ?? 0) + 1;
                }
              }
              final topBrands = brandCounts.entries.toList()
                ..sort((a, b) => b.value.compareTo(a.value));
              final brandChips = <String>[
                'All',
                ...topBrands.where((e) => e.value >= 2).map((e) => e.key),
              ];

              final listProducts = topPick != null
                  ? visibleProducts.skip(1).toList()
                  : visibleProducts;

              return Stack(
                children: [
                  RefreshIndicator(
                    onRefresh: refresh,
                    child: CustomScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      slivers: [
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
                          sliver: SliverToBoxAdapter(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                        // EDITORIAL HEADER
                        _buildHeader(
                          context,
                          totalCount: data.allScoredProducts.length,
                          retailerName: data.retailerName,
                        ),

                        const SizedBox(height: 14),

                        // MODE SWITCHER PILLS (For You vs All Products)
                        Row(
                          children: [
                            if (data.hasQuestionnaire) ...[
                              _filterPill(
                                label: context.tr(
                                  'For you (${data.recommendations.length})',
                                  'Untuk anda (${data.recommendations.length})',
                                ),
                                active: !_browseAllCatalogue,
                                onTap: () => setState(
                                  () => _browseAllCatalogue = false,
                                ),
                              ),
                              const SizedBox(width: 8),
                            ],
                            _filterPill(
                              label: context.tr(
                                'All (${data.allScoredProducts.length})',
                                'Semua (${data.allScoredProducts.length})',
                              ),
                              active: useFull,
                              onTap: () =>
                                  setState(() => _browseAllCatalogue = true),
                            ),
                            const Spacer(),
                            if (!data.hasQuestionnaire)
                              GestureDetector(
                                onTap: widget.onQuestionnaireTap,
                                child: Text(
                                  context.tr('Take quiz', 'Jawab kuiz'),
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: _pine,
                                  ),
                                ),
                              ),
                          ],
                        ),

                        const SizedBox(height: 12),

                        // FULL-PILL FROSTED SEARCH CAPSULE + SORT BUTTON
                        Row(
                          children: [
                            Expanded(
                              child: LiquidGlassBox(
                                radius: 999,
                                blurSigma: 28,
                                padding: const EdgeInsets.fromLTRB(
                                  14,
                                  3,
                                  8,
                                  3,
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.search_rounded,
                                      size: 19,
                                      color: _mutedOlive,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: TextField(
                                        controller: _searchController,
                                        onChanged: (v) =>
                                            setState(() => _searchQuery = v),
                                        style: const TextStyle(
                                          fontSize: 13.2,
                                          fontWeight: FontWeight.w600,
                                          color: _inkDeep,
                                        ),
                                        decoration: InputDecoration(
                                          hintText: context.tr(
                                            'Search brand, pencuci, or INCI',
                                            'Cari jenama, pencuci, atau INCI',
                                          ),
                                          hintStyle: const TextStyle(
                                            fontSize: 12.8,
                                            color: _mutedOlive,
                                            fontWeight: FontWeight.w500,
                                          ),
                                          border: InputBorder.none,
                                          enabledBorder: InputBorder.none,
                                          focusedBorder: InputBorder.none,
                                          filled: false,
                                          isDense: true,
                                          contentPadding:
                                              const EdgeInsets.symmetric(
                                            vertical: 10,
                                          ),
                                        ),
                                      ),
                                    ),
                                    if (_searchQuery.isNotEmpty)
                                      GestureDetector(
                                        onTap: () {
                                          _searchController.clear();
                                          setState(() => _searchQuery = '');
                                        },
                                        child: const Padding(
                                          padding: EdgeInsets.symmetric(
                                            horizontal: 4,
                                          ),
                                          child: Icon(
                                            Icons.close_rounded,
                                            size: 17,
                                            color: _mutedOlive,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            PopupMenuButton<String>(
                              initialValue: _sortBy,
                              onSelected: (v) => setState(() => _sortBy = v),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18),
                              ),
                              itemBuilder: (ctx) => [
                                PopupMenuItem(
                                  value: 'match',
                                  child: Text(
                                    context.tr('Best match', 'Padanan terbaik'),
                                  ),
                                ),
                                PopupMenuItem(
                                  value: 'suitability',
                                  child: Text(
                                    context.tr(
                                      'Ingredient suitability',
                                      'Kesesuaian ramuan',
                                    ),
                                  ),
                                ),
                                PopupMenuItem(
                                  value: 'price_asc',
                                  child: Text(
                                    context.tr(
                                      'Price: low to high',
                                      'Harga: rendah ke tinggi',
                                    ),
                                  ),
                                ),
                                PopupMenuItem(
                                  value: 'price_desc',
                                  child: Text(
                                    context.tr(
                                      'Price: high to low',
                                      'Harga: tinggi ke rendah',
                                    ),
                                  ),
                                ),
                              ],
                              child: LiquidGlassBox(
                                radius: 999,
                                blurSigma: 24,
                                child: SizedBox(
                                  width: 44,
                                  height: 44,
                                  child: Icon(
                                    Icons.tune_rounded,
                                    size: 19,
                                    color: _sortBy == 'match'
                                        ? _inkDeep
                                        : _pine,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 12),

                        // CATEGORY PILLS
                        SizedBox(
                          height: 36,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: _categories.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: 8),
                            itemBuilder: (_, idx) {
                              final cat = _categories[idx];
                              return _filterPill(
                                label: _categoryLabel(context, cat),
                                active: _selectedCategory == cat,
                                onTap: () =>
                                    setState(() => _selectedCategory = cat),
                              );
                            },
                          ),
                        ),

                        // BRAND PILLS
                        if (brandChips.length > 2) ...[
                          const SizedBox(height: 8),
                          SizedBox(
                            height: 32,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: brandChips.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(width: 7),
                              itemBuilder: (_, idx) {
                                final brand = brandChips[idx];
                                final label = brand == 'All'
                                    ? context.tr('All brands', 'Semua jenama')
                                    : '$brand (${brandCounts[brand]})';
                                return _filterPill(
                                  label: label,
                                  active: _selectedBrand == brand,
                                  compact: true,
                                  onTap: () =>
                                      setState(() => _selectedBrand = brand),
                                );
                              },
                            ),
                          ),
                        ],

                        const SizedBox(height: 14),

                        // COMPACT AI SCAN BANNER
                        _buildCompactScanBanner(data.selectedScan),

                        const SizedBox(height: 14),
                              ],
                            ),
                          ),
                        ),

                        if (isSearching && groupedSearch != null) ...[
                          if (groupedSearch.isEmpty)
                            SliverPadding(
                              padding: const EdgeInsets.symmetric(horizontal: 18),
                              sliver: SliverToBoxAdapter(
                                child: LiquidGlassBox(
                              radius: 24,
                              blurSigma: 26,
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                children: [
                                  const Icon(
                                    Icons.search_off_rounded,
                                    size: 34,
                                    color: _pine,
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    context.tr(
                                      'No matching products',
                                      'Tiada produk sepadan',
                                    ),
                                    style: AppTheme.editorial(
                                      19,
                                      color: _inkDeep,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    context.tr(
                                      '"${groupedSearch.query}" isn\'t in our ${data.allScoredProducts.length}-product Watsons Malaysia list yet. Try another brand, ingredient, or ask SkinBot for safe alternatives.',
                                      '"${groupedSearch.query}" belum tersenarai dalam katalog ${data.allScoredProducts.length} produk Watsons Malaysia kami. Cuba jenama atau ramuan lain, atau tanya SkinBot untuk alternatif.',
                                    ),
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 12.6,
                                      color: _mutedOlive,
                                      height: 1.45,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Pressable(
                                          onTap: () {
                                            _searchController.clear();
                                            setState(() => _searchQuery = '');
                                          },
                                          child: LiquidGlassBox(
                                            radius: 999,
                                            blurSigma: 20,
                                            child: SizedBox(
                                              height: 44,
                                              child: Center(
                                                child: Text(
                                                  context.tr(
                                                    'Clear search',
                                                    'Kosongkan',
                                                  ),
                                                  style: const TextStyle(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w700,
                                                    color: _inkDeep,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Pressable(
                                          onTap: () =>
                                              SkinAssistantSheet.show(context),
                                          child: Container(
                                            height: 44,
                                            decoration: BoxDecoration(
                                              color: _pine,
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                            ),
                                            child: Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                const Icon(
                                                  Icons.auto_awesome_rounded,
                                                  size: 16,
                                                  color: Colors.white,
                                                ),
                                                const SizedBox(width: 6),
                                                Text(
                                                  context.tr(
                                                    'Ask SkinBot',
                                                    'Tanya SkinBot',
                                                  ),
                                                  style: const TextStyle(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w700,
                                                    color: Colors.white,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            ),
                          )
                          else ...[
                            // SECTION 1: BRANDS & PRODUCTS STARTING WITH QUERY (LAZY)
                            if (groupedSearch
                                .brandAndProductMatches.isNotEmpty) ...[
                              SliverPadding(
                                padding: const EdgeInsets.symmetric(horizontal: 18),
                                sliver: SliverToBoxAdapter(
                                  child: SectionHeader(
                                    title: context.tr(
                                      'Brands & Products (${groupedSearch.brandAndProductMatches.length})',
                                      'Jenama & Produk (${groupedSearch.brandAndProductMatches.length})',
                                    ),
                                  ),
                                ),
                              ),
                              SliverPadding(
                                padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
                                sliver: SliverList.builder(
                                  itemCount: groupedSearch
                                      .brandAndProductMatches.length,
                                  itemBuilder: (context, i) {
                                    final p = groupedSearch
                                        .brandAndProductMatches[i];
                                    return _DiscoverProductCard(
                                      product: p,
                                      skinType: skinType,
                                      sensitivity: sensitivity,
                                      showMatchScore: data.hasQuestionnaire,
                                      isInCompare: _compareList
                                          .any((c) => c.id == p.id),
                                      onToggleCompare: () => _toggleCompare(p),
                                    );
                                  },
                                ),
                              ),
                            ],
                            // SECTION 2: BILINGUAL CATEGORY MATCHES (LAZY)
                            if (groupedSearch.categoryMatches.isNotEmpty) ...[
                              SliverPadding(
                                padding: const EdgeInsets.symmetric(horizontal: 18),
                                sliver: SliverToBoxAdapter(
                                  child: SectionHeader(
                                    title: context.tr(
                                      'Category · ${groupedSearch.matchedCategoryEn} (${groupedSearch.categoryMatches.length})',
                                      'Kategori · ${groupedSearch.matchedCategoryMs} (${groupedSearch.categoryMatches.length})',
                                    ),
                                  ),
                                ),
                              ),
                              SliverPadding(
                                padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
                                sliver: SliverList.builder(
                                  itemCount:
                                      groupedSearch.categoryMatches.length,
                                  itemBuilder: (context, i) {
                                    final p = groupedSearch.categoryMatches[i];
                                    return _DiscoverProductCard(
                                      product: p,
                                      skinType: skinType,
                                      sensitivity: sensitivity,
                                      showMatchScore: data.hasQuestionnaire,
                                      isInCompare: _compareList
                                          .any((c) => c.id == p.id),
                                      onToggleCompare: () => _toggleCompare(p),
                                    );
                                  },
                                ),
                              ),
                            ],
                            // SECTION 3: INGREDIENTS (INCI) STARTING WITH QUERY (LAZY)
                            if (groupedSearch
                                .matchedIngredients.isNotEmpty) ...[
                              SliverPadding(
                                padding: const EdgeInsets.symmetric(horizontal: 18),
                                sliver: SliverToBoxAdapter(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      SectionHeader(
                                        title: context.tr(
                                          'Ingredients · "${groupedSearch.query.toUpperCase()}..." (${groupedSearch.ingredientProductMatches.length})',
                                          'Ramuan (INCI) · "${groupedSearch.query.toUpperCase()}..." (${groupedSearch.ingredientProductMatches.length})',
                                        ),
                                      ),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 6,
                                        children: groupedSearch
                                            .matchedIngredients
                                            .map(
                                              (ing) => LiquidGlassBox(
                                                radius: 999,
                                                blurSigma: 18,
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 10,
                                                  vertical: 5,
                                                ),
                                                child: Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    const Icon(
                                                      Icons.science_outlined,
                                                      size: 13,
                                                      color: _pine,
                                                    ),
                                                    const SizedBox(width: 5),
                                                    Text(
                                                      ing,
                                                      style: const TextStyle(
                                                        fontSize: 11.5,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color: _inkDeep,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            )
                                            .toList(),
                                      ),
                                      const SizedBox(height: 10),
                                    ],
                                  ),
                                ),
                              ),
                              SliverPadding(
                                padding: const EdgeInsets.symmetric(horizontal: 18),
                                sliver: SliverList.builder(
                                  itemCount: groupedSearch
                                      .ingredientProductMatches.length
                                      .clamp(0, 25),
                                  itemBuilder: (context, i) {
                                    final p = groupedSearch
                                        .ingredientProductMatches[i];
                                    return _DiscoverProductCard(
                                      product: p,
                                      skinType: skinType,
                                      sensitivity: sensitivity,
                                      showMatchScore: data.hasQuestionnaire,
                                      isInCompare: _compareList
                                          .any((c) => c.id == p.id),
                                      onToggleCompare: () => _toggleCompare(p),
                                    );
                                  },
                                ),
                              ),
                            ],
                          ],
                        ] else if (visibleProducts.isEmpty)
                          SliverPadding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 24,
                            ),
                            sliver: SliverToBoxAdapter(
                              child: EmptyState(
                                icon: Icons.search_off_rounded,
                                title: context.tr(
                                  'No matching products',
                                  'Tiada produk dijumpai',
                                ),
                                message: context.tr(
                                  'Try clearing your search, switching category, or browsing all catalogue items.',
                                  'Cuba kosongkan carian, tukar kategori, atau lihat semua produk dalam katalog.',
                                ),
                                actionLabel: !useFull
                                    ? context.tr(
                                        'Browse all products',
                                        'Lihat semua produk',
                                      )
                                    : context.tr('Update quiz', 'Kemas kini kuiz'),
                                onAction: !useFull
                                    ? () => setState(() {
                                          _browseAllCatalogue = true;
                                          _selectedCategory = 'All';
                                          _searchQuery = '';
                                        })
                                    : widget.onQuestionnaireTap,
                              ),
                            ),
                          )
                        else ...[
                          if (topPick != null)
                            SliverPadding(
                              padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
                              sliver: SliverToBoxAdapter(
                                child: _TopPickHero(
                                  product: topPick,
                                  skinType: skinType,
                                  sensitivity: sensitivity,
                                  isInCompare: _compareList
                                      .any((p) => p.id == topPick.id),
                                  onToggleCompare: () =>
                                      _toggleCompare(topPick),
                                ),
                              ),
                            ),
                          if (listProducts.isNotEmpty) ...[
                            SliverPadding(
                              padding: const EdgeInsets.symmetric(horizontal: 18),
                              sliver: SliverToBoxAdapter(
                                child: SectionHeader(
                                  title: useFull
                                      ? context.tr(
                                          '${data.retailerName} (${listProducts.length})',
                                          'Katalog ${data.retailerName} (${listProducts.length})',
                                        )
                                      : context.tr(
                                          'More tailored picks (${listProducts.length})',
                                          'Lagi cadangan sesuai (${listProducts.length})',
                                        ),
                                  actionLabel: context.tr(
                                    'Tap Compare on 2–3 items',
                                    'Pilih 2–3 untuk banding',
                                  ),
                                ),
                              ),
                            ),
                            // TRUE LAZY VIRTUALIZATION: only builds the ~4 visible cards!
                            SliverPadding(
                              padding: const EdgeInsets.symmetric(horizontal: 18),
                              sliver: SliverList.builder(
                                itemCount: listProducts.length,
                                itemBuilder: (context, i) {
                                  final product = listProducts[i];
                                  return _DiscoverProductCard(
                                    product: product,
                                    skinType: skinType,
                                    sensitivity: sensitivity,
                                    showMatchScore: data.hasQuestionnaire,
                                    isInCompare: _compareList
                                        .any((p) => p.id == product.id),
                                    onToggleCompare: () =>
                                        _toggleCompare(product),
                                  );
                                },
                              ),
                            ),
                          ],
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
                            sliver: SliverToBoxAdapter(
                              child: _buildDisclaimer(context),
                            ),
                          ),
                        ],
                        SliverToBoxAdapter(
                          child: SizedBox(
                            height: _compareList.isNotEmpty ? 196 : 124,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // FLOATING LIQUID GLASS COMPARE BAR (Same-Category Aware, clear of SkinBot)
                  if (_compareList.isNotEmpty)
                    Positioned(
                      left: 14,
                      right: 88,
                      bottom: 96,
                      child: LiquidGlassBox(
                        radius: 26,
                        blurSigma: 22,
                        enableBackdropBlur: true,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                        gradient: AppTheme.emeraldGlassGradient,
                        darkSurface: true,
                        shadows: AppTheme.glowShadow,
                        child: Builder(
                          builder: (context) {
                            final activeCat =
                                CompareScreen.normalizeCompareCategory(
                              _compareList.first,
                            );
                            final canFilter = _categories.contains(activeCat) &&
                                _selectedCategory != activeCat;
                            return Row(
                              children: [
                                const Icon(
                                  Icons.compare_arrows_rounded,
                                  color: AppTheme.peach,
                                  size: 20,
                                ),
                                const SizedBox(width: 9),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        '$activeCat (${_compareList.length}/3)',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      if (canFilter)
                                        GestureDetector(
                                          onTap: () => setState(
                                            () => _selectedCategory = activeCat,
                                          ),
                                          child: Text(
                                            context.tr(
                                              'Filter ${activeCat}s',
                                              'Tapis $activeCat',
                                            ),
                                            style: const TextStyle(
                                              color: Color(0xFFD8F3D0),
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                TextButton(
                                  onPressed: () =>
                                      setState(_compareList.clear),
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                    ),
                                    minimumSize: Size.zero,
                                  ),
                                  child: Text(
                                    context.tr('Clear', 'Padam'),
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                ElevatedButton(
                                  onPressed: _compareList.length < 2
                                      ? null
                                      : () {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) => CompareScreen(
                                                products: List.of(_compareList),
                                                skinType: skinType,
                                                sensitivity: sensitivity,
                                              ),
                                            ),
                                          );
                                        },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.white,
                                    foregroundColor: _pine,
                                    disabledBackgroundColor:
                                        Colors.white.withValues(alpha: 0.22),
                                    disabledForegroundColor: Colors.white70,
                                    minimumSize: const Size(0, 38),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 13,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                  ),
                                  child: Text(
                                    _compareList.length < 2
                                        ? context.tr('+1 more', '+1 lagi')
                                        : context.tr('Compare', 'Banding'),
                                    style: const TextStyle(
                                      fontSize: 12.2,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildCompactScanBanner(ScanRecord? scan) {
    if (scan == null) {
      return LiquidGlassBox(
        radius: 22,
        blurSigma: 24,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.65),
              ),
              child: const Icon(
                Icons.face_retouching_natural,
                color: _pine,
                size: 18,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Text(
                context.tr(
                  'Ranking uses your Skin Quiz profile. Select a face scan in Progress to combine both.',
                  'Susunan guna profil Kuiz Kulit anda. Pilih imbasan wajah di tab Kemajuan untuk gabungkan kedua-duanya.',
                ),
                style: const TextStyle(
                  fontSize: 12,
                  color: _mutedOlive,
                  height: 1.38,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final eligible = scan.confidence >= 80;
    final st = SkinTypeStyle.of(scan.skinType);

    return LiquidGlassBox(
      radius: 22,
      blurSigma: 24,
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: PlatformScanImage(
              imagePath: scan.imagePath,
              width: 44,
              height: 44,
              fit: BoxFit.cover,
              fallback: Container(
                width: 44,
                height: 44,
                color: st.tint,
                child: Icon(st.icon, color: st.color, size: 22),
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
                    'Face scan: ${st.en} (${scan.confidence.toStringAsFixed(1)}%)',
                    'Imbasan wajah: ${st.ms} (${scan.confidence.toStringAsFixed(1)}%)',
                  ),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                    color: _inkDeep,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  eligible
                      ? context.tr(
                          'Active in hybrid scan + quiz ranking (≥80%)',
                          'Aktif dalam susunan hibrid imbasan + kuiz (≥80%)',
                        )
                      : context.tr(
                          'Below 80% threshold, using quiz ranking',
                          'Bawah ambang 80%, menggunakan susunan kuiz',
                        ),
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: eligible ? AppTheme.success : AppTheme.warning,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDisclaimer(BuildContext context) {
    return LiquidGlassBox(
      radius: 20,
      blurSigma: 20,
      padding: const EdgeInsets.all(14),
      child: Text(
        context.tr(
          'Product matches and ingredient analyses are educational heuristics based on Watsons Malaysia catalogue data. They are not medical advice or clinical prescriptions.',
          'Padanan produk dan analisis ramuan adalah panduan pendidikan berdasarkan data katalog Watsons Malaysia, bukan nasihat atau preskripsi perubatan.',
        ),
        style: const TextStyle(
          fontSize: 11.2,
          color: _mutedOlive,
          height: 1.45,
        ),
      ),
    );
  }
}

class _DiscoverData {
  final List<Product> allScoredProducts;
  final List<Product> recommendations;
  final bool hasQuestionnaire;
  final ScanRecord? selectedScan;
  final Map<String, dynamic>? answers;
  final String retailerName;

  const _DiscoverData({
    required this.allScoredProducts,
    required this.recommendations,
    required this.hasQuestionnaire,
    required this.selectedScan,
    required this.answers,
    this.retailerName = 'Watsons Malaysia',
  });
}

class _TopPickHero extends StatelessWidget {
  final Product product;
  final String? skinType;
  final String? sensitivity;
  final bool isInCompare;
  final VoidCallback onToggleCompare;

  const _TopPickHero({
    required this.product,
    required this.skinType,
    required this.sensitivity,
    required this.isInCompare,
    required this.onToggleCompare,
  });

  static const Color _pine = Color(0xFF1C3A23);

  @override
  Widget build(BuildContext context) {
    final report = IngredientAnalyzer.analyze(
      product,
      skinType: skinType,
      sensitivity: sensitivity,
    );

    return Pressable(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ProductDetailScreen(
              product: product,
              skinType: skinType,
              sensitivity: sensitivity,
            ),
          ),
        );
      },
      child: LiquidGlassBox(
        radius: 28,
        blurSigma: 30,
        gradient: AppTheme.emeraldGlassGradient,
        darkSurface: true,
        shadows: AppTheme.glowShadow,
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  context.tr('Top match for your skin', 'Padanan utama anda'),
                  style: const TextStyle(
                    color: Color(0xFFE5DAC0),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.94),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${product.matchPercent}% ${context.tr('match', 'padan')}',
                    style: const TextStyle(
                      color: _pine,
                      fontSize: 11.8,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                ProductThumb(
                  category: product.category,
                  imageUrl: product.imageUrl,
                  size: 68,
                  radius: 18,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        product.brand.toUpperCase(),
                        style: const TextStyle(
                          color: AppTheme.peach,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.9,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        product.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        product.priceRM != null
                            ? 'RM ${product.priceRM!.toStringAsFixed(2)}'
                                '${product.productSize.isNotEmpty ? ' · ${product.productSize}' : ''}'
                            : 'TBA',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.92),
                          fontSize: 13.8,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (product.recommendationReasons.isNotEmpty) ...[
              const SizedBox(height: 14),
              ...product.recommendationReasons.take(2).map(
                    (r) => Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.check_circle_outline,
                            size: 14.5,
                            color: AppTheme.peach,
                          ),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              r,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.90),
                                fontSize: 12.2,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
            ],
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Pressable(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => IngredientAnalysisScreen(
                            product: product,
                            skinType: skinType,
                            sensitivity: sensitivity,
                          ),
                        ),
                      );
                    },
                    child: Container(
                      height: 42,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.95),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        context.tr(
                          'Decode ${report.totalCount} ingredients',
                          'Analisis ${report.totalCount} ramuan',
                        ),
                        style: const TextStyle(
                          color: _pine,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Pressable(
                  onTap: onToggleCompare,
                  child: Container(
                    height: 42,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: isInCompare
                          ? Colors.white
                          : Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.30),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          isInCompare
                              ? Icons.check_rounded
                              : Icons.compare_arrows_rounded,
                          size: 16,
                          color: isInCompare ? _pine : Colors.white,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          context.tr('Compare', 'Banding'),
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: isInCompare ? _pine : Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DiscoverProductCard extends StatelessWidget {
  final Product product;
  final String? skinType;
  final String? sensitivity;
  final bool showMatchScore;
  final bool isInCompare;
  final VoidCallback onToggleCompare;

  const _DiscoverProductCard({
    required this.product,
    required this.skinType,
    required this.sensitivity,
    required this.showMatchScore,
    required this.isInCompare,
    required this.onToggleCompare,
  });

  static const Color _pine = Color(0xFF1C3A23);
  static const Color _inkDeep = Color(0xFF142117);
  static const Color _mutedOlive = Color(0xFF4E6251);

  @override
  Widget build(BuildContext context) {
    final report = IngredientAnalyzer.analyze(
      product,
      skinType: skinType,
      sensitivity: sensitivity,
    );

    final hasAi = product.recommendationReasons.any(
      (r) => r.startsWith('AI face scan:'),
    );

    return Pressable(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ProductDetailScreen(
              product: product,
              skinType: skinType,
              sensitivity: sensitivity,
            ),
          ),
        );
      },
      child: LiquidGlassBox(
        radius: 24,
        blurSigma: 26,
        margin: const EdgeInsets.only(bottom: 13),
        padding: const EdgeInsets.all(15),
        border: isInCompare ? Border.all(color: _pine, width: 1.6) : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ProductThumb(
                  category: product.category,
                  imageUrl: product.imageUrl,
                  size: 62,
                  radius: 16,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        product.brand.toUpperCase(),
                        style: const TextStyle(
                          fontSize: 10.2,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.7,
                          color: _mutedOlive,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        product.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          height: 1.25,
                          color: _inkDeep,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Text(
                            product.priceRM != null
                                ? 'RM ${product.priceRM!.toStringAsFixed(2)}'
                                : 'TBA',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF254D2E),
                            ),
                          ),
                          if (product.productSize.isNotEmpty) ...[
                            const SizedBox(width: 6),
                            Text(
                              '· ${product.productSize}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: _mutedOlive,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                if (showMatchScore && product.matchPercent > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E4025).withValues(alpha: 0.11),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      children: [
                        Text(
                          '${product.matchPercent}%',
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF254D2E),
                          ),
                        ),
                        Text(
                          context.tr('match', 'padan'),
                          style: const TextStyle(
                            fontSize: 9.8,
                            color: _mutedOlive,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 11),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _quietChip(product.category),
                if (hasAi)
                  _quietChip(
                    context.tr('Scan + Quiz', 'Imbasan + Kuiz'),
                    highlight: true,
                  ),
                ...report.keyActives.take(2).map(
                      (a) => _quietChip(a.displayName),
                    ),
              ],
            ),
            const SizedBox(height: 11),
            Divider(
              height: 1,
              color: _pine.withValues(alpha: 0.10),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => IngredientAnalysisScreen(
                          product: product,
                          skinType: skinType,
                          sensitivity: sensitivity,
                        ),
                      ),
                    );
                  },
                  child: Row(
                    children: [
                      const Icon(
                        Icons.science_outlined,
                        size: 15.5,
                        color: _pine,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        context.tr(
                          'Ingredients (${report.totalCount})',
                          'Ramuan (${report.totalCount})',
                        ),
                        style: const TextStyle(
                          fontSize: 12.4,
                          fontWeight: FontWeight.w700,
                          color: _pine,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                Pressable(
                  onTap: onToggleCompare,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: isInCompare
                          ? _pine
                          : Colors.white.withValues(alpha: 0.68),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: isInCompare
                            ? _pine
                            : Colors.white.withValues(alpha: 0.90),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          isInCompare
                              ? Icons.check_rounded
                              : Icons.compare_arrows_rounded,
                          size: 14,
                          color: isInCompare ? Colors.white : _pine,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          isInCompare
                              ? context.tr('Added', 'Dipilih')
                              : context.tr('Compare', 'Banding'),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: isInCompare ? Colors.white : _pine,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _quietChip(String label, {bool highlight = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: highlight
            ? const Color(0xFF1E4025).withValues(alpha: 0.11)
            : Colors.white.withValues(alpha: 0.58),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: highlight
              ? _pine.withValues(alpha: 0.22)
              : Colors.white.withValues(alpha: 0.85),
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: highlight ? _pine : _inkDeep,
        ),
      ),
    );
  }
}
