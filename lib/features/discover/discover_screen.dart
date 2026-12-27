import '../../core/widgets/platform_scan_image.dart';

import 'package:flutter/material.dart';

import '../../core/l10n/app_language.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';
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
    final products = await ProductDataService().loadProducts();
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
    );

    if (answers == null) {
      return _DiscoverData(
        allScoredProducts: scoredAll,
        recommendations: const [],
        hasQuestionnaire: false,
        selectedScan: selectedScan,
        answers: null,
      );
    }

    final recommendations = RecommendationService.recommendProducts(
      products: products,
      answers: answers,
      aiSkinType: selectedScan?.skinType,
      aiConfidence: selectedScan?.confidence,
    );

    return _DiscoverData(
      allScoredProducts: scoredAll,
      recommendations: recommendations,
      hasQuestionnaire: true,
      selectedScan: selectedScan,
      answers: answers,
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
      final activeCat = CompareScreen.normalizeCompareCategory(_compareList.first);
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
        list.sort((a, b) =>
            (a.priceRM ?? 999999).compareTo(b.priceRM ?? 999999));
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.cream,
      appBar: AppBar(
        title: Text(
          context.tr('Discover Skincare', 'Teroka Produk'),
          style: AppTheme.editorial(23),
        ),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 16),
            child: LanguageToggle(),
          ),
        ],
      ),
      body: VerdiktAuraBackdrop(
        child: FutureBuilder<_DiscoverData>(
        future: _dataFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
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
              title: context.tr('Catalogue Unavailable', 'Katalog Tidak Tersedia'),
              message: context.tr(
                'Unable to read product catalogue.',
                'Tidak dapat membaca katalog produk.',
              ),
            );
          }

          if (!data.hasQuestionnaire && !_browseAllCatalogue) {
            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(28, 16, 28, 120),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 96,
                      height: 96,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: AppTheme.softGradient,
                      ),
                      child: const Icon(
                        Icons.auto_awesome,
                        size: 42,
                        color: AppTheme.plum,
                      ),
                    ),
                    const SizedBox(height: 22),
                    Text(
                      context.tr(
                        'Personalise Your Matches',
                        'Peribadikan Cadangan Anda',
                      ),
                      textAlign: TextAlign.center,
                      style: AppTheme.display(26),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      context.tr(
                        'Take our 2-minute skin quiz to unlock tailored product match scores, ingredient suitability and routine picks.',
                        'Jawab kuiz kulit 2 minit kami untuk membuka skor padanan produk, analisis kesesuaian ramuan dan pilihan rutin.',
                      ),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppTheme.muted,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 24),
                    GradientButton(
                      label: context.tr(
                        'Take Skin Quiz',
                        'Mula Kuiz Kulit',
                      ),
                      icon: Icons.quiz_outlined,
                      onPressed: widget.onQuestionnaireTap,
                    ),
                    const SizedBox(height: 12),
                    TextButton.icon(
                      onPressed: () =>
                          setState(() => _browseAllCatalogue = true),
                      icon: const Icon(Icons.grid_view_rounded, size: 18),
                      label: Text(
                        context.tr(
                          'Or browse all ${data.allScoredProducts.length} Watsons products',
                          'Atau lihat kesemua ${data.allScoredProducts.length} produk Watsons',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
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
              ? ProductSearchHelper.searchGrouped(filteredBase, _searchQuery)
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
                child: ListView(
                  padding: EdgeInsets.fromLTRB(
                    18,
                    6,
                    18,
                    _compareList.isNotEmpty ? 190 : 120,
                  ),
                  children: [
                    // MODE SWITCHER (Matches vs All Catalogue)
                    Row(
                      children: [
                        if (data.hasQuestionnaire) ...[
                          _modeTab(
                            label: context.tr(
                              'For You (${data.recommendations.length})',
                              'Untuk Anda (${data.recommendations.length})',
                            ),
                            active: !_browseAllCatalogue,
                            onTap: () =>
                                setState(() => _browseAllCatalogue = false),
                          ),
                          const SizedBox(width: 8),
                        ],
                        _modeTab(
                          label: context.tr(
                            'All Products (${data.allScoredProducts.length})',
                            'Semua Produk (${data.allScoredProducts.length})',
                          ),
                          active: useFull,
                          onTap: () =>
                              setState(() => _browseAllCatalogue = true),
                        ),
                        const Spacer(),
                        if (!data.hasQuestionnaire)
                          TextButton(
                            onPressed: widget.onQuestionnaireTap,
                            child: Text(context.tr('Take Quiz', 'Jawab Kuiz')),
                          ),
                      ],
                    ),

                    const SizedBox(height: 12),

                    // SEARCH + SORT
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _searchController,
                            onChanged: (v) => setState(() => _searchQuery = v),
                            decoration: InputDecoration(
                              hintText: context.tr(
                                'Type a letter (e.g. N), brand, pencuci or INCI...',
                                'Taip huruf (cth: N), jenama, pencuci atau bahan...',
                              ),
                              prefixIcon: const Icon(Icons.search, size: 20),
                              suffixIcon: _searchQuery.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.close_rounded, size: 18),
                                      onPressed: () {
                                        _searchController.clear();
                                        setState(() => _searchQuery = '');
                                      },
                                    )
                                  : null,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        PopupMenuButton<String>(
                          initialValue: _sortBy,
                          onSelected: (v) => setState(() => _sortBy = v),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          itemBuilder: (ctx) => [
                            PopupMenuItem(
                              value: 'match',
                              child: Text(
                                context.tr('Best Match', 'Padanan Terbaik'),
                              ),
                            ),
                            PopupMenuItem(
                              value: 'suitability',
                              child: Text(
                                context.tr(
                                  'Ingredient Suitability',
                                  'Kesesuaian Ramuan',
                                ),
                              ),
                            ),
                            PopupMenuItem(
                              value: 'price_asc',
                              child: Text(
                                context.tr(
                                  'Price: Low to High',
                                  'Harga: Rendah ke Tinggi',
                                ),
                              ),
                            ),
                            PopupMenuItem(
                              value: 'price_desc',
                              child: Text(
                                context.tr(
                                  'Price: High to Low',
                                  'Harga: Tinggi ke Rendah',
                                ),
                              ),
                            ),
                          ],
                          child: Container(
                            height: 48,
                            width: 48,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: AppTheme.line),
                            ),
                            child: const Icon(
                              Icons.tune_rounded,
                              color: AppTheme.plum,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 12),

                    // CATEGORY CHIPS
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: _categories.map((cat) {
                          final selected = _selectedCategory == cat;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(_categoryLabel(context, cat)),
                              selected: selected,
                              onSelected: (_) =>
                                  setState(() => _selectedCategory = cat),
                              selectedColor: AppTheme.plum,
                              backgroundColor: Colors.white,
                              showCheckmark: false,
                              labelStyle: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: selected ? Colors.white : AppTheme.ink,
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),

                    // BRAND FILTER CHIPS
                    if (brandChips.length > 2) ...[
                      const SizedBox(height: 8),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: brandChips.map((brand) {
                            final selected = _selectedBrand == brand;
                            final label = brand == 'All'
                                ? context.tr('All Brands', 'Semua Jenama')
                                : '$brand (${brandCounts[brand]})';
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(label),
                                selected: selected,
                                onSelected: (_) =>
                                    setState(() => _selectedBrand = brand),
                                selectedColor: AppTheme.roseDeep,
                                backgroundColor: Colors.white,
                                showCheckmark: false,
                                visualDensity: VisualDensity.compact,
                                labelStyle: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: selected ? Colors.white : AppTheme.plum,
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ],

                    const SizedBox(height: 10),

                    // QUICK NEXT-STEP HINT FOR FIRST-TIME USERS
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.plum.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.tips_and_updates_outlined,
                            size: 16,
                            color: AppTheme.plum,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              context.tr(
                                'Next: Tap any product to decode INCI, or tap + Compare on 2–3 items for a side-by-side verdict.',
                                'Seterusnya: Tekan mana-mana produk untuk semak INCI, atau tekan + Banding pada 2–3 item.',
                              ),
                              style: const TextStyle(
                                fontSize: 11.8,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.plum,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 14),

                    // AI SCAN BANNER
                    _buildCompactScanBanner(data.selectedScan),

                    const SizedBox(height: 14),

                    if (isSearching && groupedSearch != null) ...[
                      if (groupedSearch.isEmpty)
                        SoftCard(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            children: [
                              const Icon(
                                Icons.search_off_rounded,
                                size: 36,
                                color: AppTheme.plum,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                context.tr(
                                  'No Matching Products Found',
                                  'Produk Tidak Dijumpai',
                                ),
                                style: AppTheme.display(17),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                context.tr(
                                  '"${groupedSearch.query}" isn\'t in our 356-product Watsons Malaysia catalogue yet. Try another brand, ingredient, or ask SkinBot for safe alternatives matched to your skin!',
                                  '"${groupedSearch.query}" belum tersenarai dalam katalog 356 produk Watsons Malaysia kami. Cuba cari jenama atau ramuan lain, atau tanya SkinBot untuk alternatif yang sesuai dengan kulit anda!',
                                ),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 12.8,
                                  color: AppTheme.muted,
                                  height: 1.45,
                                ),
                              ),
                              const SizedBox(height: 14),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: () {
                                        _searchController.clear();
                                        setState(() => _searchQuery = '');
                                      },
                                      child: Text(context.tr('Clear Search', 'Kosongkan')),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: GradientButton(
                                      height: 46,
                                      label: context.tr('Ask SkinBot', 'Tanya SkinBot'),
                                      icon: Icons.auto_awesome_rounded,
                                      onPressed: () => SkinAssistantSheet.show(context),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        )
                      else ...[
                        // SECTION 1: BRANDS & PRODUCTS STARTING WITH QUERY
                        if (groupedSearch.brandAndProductMatches.isNotEmpty) ...[
                          SectionHeader(
                            title: context.tr(
                              'Brands & Products (${groupedSearch.brandAndProductMatches.length})',
                              'Jenama & Produk (${groupedSearch.brandAndProductMatches.length})',
                            ),
                          ),
                          ...groupedSearch.brandAndProductMatches.map(
                            (p) => _DiscoverProductCard(
                              product: p,
                              skinType: skinType,
                              sensitivity: sensitivity,
                              showMatchScore: data.hasQuestionnaire,
                              isInCompare: _compareList.any((c) => c.id == p.id),
                              onToggleCompare: () => _toggleCompare(p),
                            ),
                          ),
                          const SizedBox(height: 10),
                        ],
                        // SECTION 2: BILINGUAL CATEGORY MATCHES (e.g. "pencuci muka" -> Cleanser)
                        if (groupedSearch.categoryMatches.isNotEmpty) ...[
                          SectionHeader(
                            title: context.tr(
                              'Category · ${groupedSearch.matchedCategoryEn} (${groupedSearch.categoryMatches.length})',
                              'Kategori · ${groupedSearch.matchedCategoryMs} (${groupedSearch.categoryMatches.length})',
                            ),
                          ),
                          ...groupedSearch.categoryMatches.map(
                            (p) => _DiscoverProductCard(
                              product: p,
                              skinType: skinType,
                              sensitivity: sensitivity,
                              showMatchScore: data.hasQuestionnaire,
                              isInCompare: _compareList.any((c) => c.id == p.id),
                              onToggleCompare: () => _toggleCompare(p),
                            ),
                          ),
                          const SizedBox(height: 10),
                        ],
                        // SECTION 3: INGREDIENTS (INCI) STARTING WITH QUERY
                        if (groupedSearch.matchedIngredients.isNotEmpty) ...[
                          SectionHeader(
                            title: context.tr(
                              'Ingredients · "${groupedSearch.query.toUpperCase()}..." (${groupedSearch.ingredientProductMatches.length})',
                              'Ramuan (INCI) · "${groupedSearch.query.toUpperCase()}..." (${groupedSearch.ingredientProductMatches.length})',
                            ),
                          ),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: groupedSearch.matchedIngredients
                                .map(
                                  (ing) => TagChip(
                                    label: ing,
                                    color: AppTheme.plum,
                                    icon: Icons.science_outlined,
                                  ),
                                )
                                .toList(),
                          ),
                          const SizedBox(height: 10),
                          ...groupedSearch.ingredientProductMatches.take(25).map(
                            (p) => _DiscoverProductCard(
                              product: p,
                              skinType: skinType,
                              sensitivity: sensitivity,
                              showMatchScore: data.hasQuestionnaire,
                              isInCompare: _compareList.any((c) => c.id == p.id),
                              onToggleCompare: () => _toggleCompare(p),
                            ),
                          ),
                        ],
                      ],
                    ] else if (visibleProducts.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 28),
                        child: EmptyState(
                          icon: Icons.search_off_rounded,
                          title: context.tr(
                            'No Matching Products',
                            'Tiada Produk Dijumpai',
                          ),
                          message: context.tr(
                            'Try clearing your search, switching category or browsing all catalogue items.',
                            'Cuba kosongkan carian, tukar kategori atau lihat semua produk dalam katalog.',
                          ),
                          actionLabel: !useFull
                              ? context.tr(
                                  'Browse All Products',
                                  'Lihat Semua Produk',
                                )
                              : context.tr('Update Quiz', 'Kemas Kini Kuiz'),
                          onAction: !useFull
                              ? () => setState(() {
                                    _browseAllCatalogue = true;
                                    _selectedCategory = 'All';
                                    _searchQuery = '';
                                  })
                              : widget.onQuestionnaireTap,
                        ),
                      )
                    else ...[
                      if (topPick != null) ...[
                        _TopPickHero(
                          product: topPick,
                          skinType: skinType,
                          sensitivity: sensitivity,
                          isInCompare:
                              _compareList.any((p) => p.id == topPick.id),
                          onToggleCompare: () => _toggleCompare(topPick),
                        ),
                        const SizedBox(height: 18),
                      ],
                      if (listProducts.isNotEmpty) ...[
                        SectionHeader(
                          title: useFull
                              ? context.tr(
                                  'Watsons Catalogue (${listProducts.length})',
                                  'Katalog Watsons (${listProducts.length})',
                                )
                              : context.tr(
                                  'More Tailored Picks (${listProducts.length})',
                                  'Lagi Cadangan Sesuai (${listProducts.length})',
                                ),
                          actionLabel: context.tr(
                            'Select 2–3 to compare',
                            'Pilih 2–3 untuk banding',
                          ),
                        ),
                        ...List.generate(listProducts.length, (i) {
                          final product = listProducts[i];
                          return FadeSlideIn(
                            index: i.clamp(0, 6),
                            child: _DiscoverProductCard(
                              product: product,
                              skinType: skinType,
                              sensitivity: sensitivity,
                              showMatchScore: data.hasQuestionnaire,
                              isInCompare:
                                  _compareList.any((p) => p.id == product.id),
                              onToggleCompare: () => _toggleCompare(product),
                            ),
                          );
                        }),
                      ],
                      const SizedBox(height: 12),
                      _buildDisclaimer(context),
                    ],
                  ],
                ),
              ),

              // FLOATING iOS 26 LIQUID GLASS COMPARE BAR (Same-Category Aware, clear of SkinBot!)
              if (_compareList.isNotEmpty)
                Positioned(
                  left: 14,
                  right: 88,
                  bottom: 96,
                  child: LiquidGlassBox(
                    radius: 24,
                    blurSigma: 24,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    gradient: LinearGradient(
                      colors: [
                        AppTheme.deepForest.withValues(alpha: 0.90),
                        AppTheme.obsidian.withValues(alpha: 0.88),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    shadows: AppTheme.glowShadow,
                    child: Builder(
                      builder: (context) {
                        final activeCat = CompareScreen.normalizeCompareCategory(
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
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    context.tr(
                                      '$activeCat (${_compareList.length}/3)',
                                      '$activeCat (${_compareList.length}/3)',
                                    ),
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
                                          'Tap to filter ${activeCat}s →',
                                          'Tekan untuk tapis $activeCat →',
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
                              onPressed: () => setState(_compareList.clear),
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
                                foregroundColor: AppTheme.deepForest,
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
    );
  }

  Widget _modeTab({
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 10),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: active ? AppTheme.obsidian : Colors.transparent,
              width: 2.4,
            ),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: active ? FontWeight.w800 : FontWeight.w600,
            color: active ? AppTheme.ink : AppTheme.muted,
          ),
        ),
      ),
    );
  }

  Widget _buildCompactScanBanner(ScanRecord? scan) {
    if (scan == null) {
      return SoftCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            const Icon(
              Icons.face_retouching_natural,
              color: AppTheme.plumLight,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                context.tr(
                  'No AI scan selected — ranking uses your Skin Quiz profile. Select a scan in Progress to combine AI + Quiz.',
                  'Tiada imbasan AI dipilih — susunan guna profil Kuiz Kulit. Pilih imbasan di tab Kemajuan untuk gabung AI + Kuiz.',
                ),
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTheme.muted,
                  height: 1.35,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final eligible = scan.confidence >= 80;
    final st = SkinTypeStyle.of(scan.skinType);

    return SoftCard(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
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
                    'AI Scan: ${st.en} (${scan.confidence.toStringAsFixed(1)}%)',
                    'Imbasan AI: ${st.ms} (${scan.confidence.toStringAsFixed(1)}%)',
                  ),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  eligible
                      ? context.tr(
                          'Active in AI + Quiz hybrid ranking (≥80%)',
                          'Aktif dalam susunan hibrid AI + Kuiz (≥80%)',
                        )
                      : context.tr(
                          'Below 80% threshold — Quiz ranking used',
                          'Bawah ambang 80% — susunan Kuiz digunakan',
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
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.sand.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        context.tr(
          'Disclaimer: Product matches and ingredient analyses are educational heuristics based on Watsons Malaysia catalogue data. They are not medical advice or clinical prescriptions.',
          'Penafian: Padanan produk dan analisis ramuan adalah panduan pendidikan berdasarkan data katalog Watsons Malaysia, bukan nasihat atau preskripsi perubatan.',
        ),
        style: const TextStyle(
          fontSize: 11,
          color: AppTheme.muted,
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

  const _DiscoverData({
    required this.allScoredProducts,
    required this.recommendations,
    required this.hasQuestionnaire,
    required this.selectedScan,
    required this.answers,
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

  @override
  Widget build(BuildContext context) {
    final report = IngredientAnalyzer.analyze(
      product,
      skinType: skinType,
      sensitivity: sensitivity,
    );

    return SoftCard(
      gradient: AppTheme.heroGradient,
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.auto_awesome,
                      color: Colors.white,
                      size: 14,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      context.tr('#1 TOP MATCH FOR YOU', 'PILIHAN #1 UNTUK ANDA'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${product.matchPercent}% ${context.tr('Match', 'Padan')}',
                  style: const TextStyle(
                    color: AppTheme.plum,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              ProductThumb(category: product.category, imageUrl: product.imageUrl, size: 68, radius: 20),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.brand.toUpperCase(),
                      style: const TextStyle(
                        color: AppTheme.peach,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.0,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      product.name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      product.priceRM != null
                          ? 'RM ${product.priceRM!.toStringAsFixed(2)}'
                              '${product.productSize.isNotEmpty ? ' · ${product.productSize}' : ''}'
                          : 'TBA',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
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
                          size: 15,
                          color: AppTheme.peach,
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            r,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12.5,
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
                child: GestureDetector(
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
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      context.tr(
                        'Decode ${report.totalCount} Ingredients',
                        'Analisis ${report.totalCount} Ramuan',
                      ),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              GestureDetector(
                onTap: onToggleCompare,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: isInCompare ? Colors.white : Colors.white24,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isInCompare
                            ? Icons.check_rounded
                            : Icons.compare_arrows_rounded,
                        size: 16,
                        color: isInCompare ? AppTheme.plum : Colors.white,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        context.tr('Compare', 'Banding'),
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: isInCompare ? AppTheme.plum : Colors.white,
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

    return SoftCard(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(15),
      border: isInCompare
          ? Border.all(color: AppTheme.plum, width: 1.6)
          : null,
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ProductThumb(category: product.category, imageUrl: product.imageUrl, size: 60),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.brand.toUpperCase(),
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: AppTheme.roseDeep,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      product.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        height: 1.25,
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
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.plum,
                          ),
                        ),
                        if (product.productSize.isNotEmpty) ...[
                          const SizedBox(width: 6),
                          Text(
                            '· ${product.productSize}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.muted,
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
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppTheme.plum.withValues(alpha: 0.09),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    children: [
                      Text(
                        '${product.matchPercent}%',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.plum,
                        ),
                      ),
                      Text(
                        context.tr('match', 'padan'),
                        style: const TextStyle(
                          fontSize: 10,
                          color: AppTheme.muted,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              TagChip(label: product.category, color: AppTheme.plumLight),
              if (hasAi)
                TagChip(
                  label: context.tr('AI + Quiz', 'AI + Kuiz'),
                  color: AppTheme.success,
                  icon: Icons.auto_awesome,
                ),
              ...report.keyActives.take(2).map(
                    (a) => TagChip(
                      label: a.displayName,
                      color: AppTheme.success,
                    ),
                  ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1),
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
                      size: 16,
                      color: AppTheme.plum,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      context.tr(
                        'Ingredients (${report.totalCount})',
                        'Ramuan (${report.totalCount})',
                      ),
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.plum,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: onToggleCompare,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                  decoration: BoxDecoration(
                    color: isInCompare
                        ? AppTheme.plum
                        : AppTheme.plum.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isInCompare
                            ? Icons.check_rounded
                            : Icons.compare_arrows_rounded,
                        size: 14,
                        color: isInCompare ? Colors.white : AppTheme.plum,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        isInCompare
                            ? context.tr('Added', 'Dipilih')
                            : context.tr('Compare', 'Banding'),
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: isInCompare ? Colors.white : AppTheme.plum,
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
    );
  }
}
