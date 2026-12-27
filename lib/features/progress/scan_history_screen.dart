import '../../core/widgets/platform_scan_image.dart';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../core/l10n/app_language.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';
import '../../services/scan_history_storage.dart';

class ScanHistoryScreen extends StatefulWidget {
  final bool isActive;

  const ScanHistoryScreen({super.key, required this.isActive});

  @override
  State<ScanHistoryScreen> createState() => _ScanHistoryScreenState();
}

class _ScanHistoryScreenState extends State<ScanHistoryScreen> {
  final ScanHistoryStorage _storage = ScanHistoryStorage();

  List<ScanRecord> _scans = [];
  String? _selectedScanKey;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadScans();
  }

  @override
  void didUpdateWidget(covariant ScanHistoryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isActive && widget.isActive) {
      _loadScans();
    }
  }

  Future<void> _loadScans() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final scans = await _storage.getScans();
      final selectedKey = await _storage.getSelectedScanKey();
      if (!mounted) return;
      setState(() {
        _scans = scans;
        _selectedScanKey = selectedKey;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _selectScan(ScanRecord record) async {
    try {
      await _storage.setSelectedScan(record);
      if (!mounted) return;
      setState(() => _selectedScanKey = _storage.scanKey(record));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr(
              'Scan selected for product recommendations.',
              'Imbasan dipilih untuk cadangan produk.',
            ),
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $error')),
      );
    }
  }

  Future<void> _deleteScan(ScanRecord record) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.tr('Delete scan?', 'Padam rekod imbasan?')),
        content: Text(
          context.tr(
            'This scan and its saved face crop will be permanently removed.',
            'Rekod imbasan dan gambar wajah yang disimpan akan dipadam.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(context.tr('Cancel', 'Batal')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(
              context.tr('Delete', 'Padam'),
              style: const TextStyle(color: AppTheme.danger),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await _storage.deleteScan(record);
      await PlatformScanImage.deleteLocalFile(record.imagePath);
      await _loadScans();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.tr('Scan deleted.', 'Imbasan dipadam.')),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $error')),
      );
    }
  }

  String _formatDate(DateTime date) {
    final local = date.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final year = local.year;
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$day/$month/$year · $hour:$minute';
  }

  String _mostFrequentSkinType() {
    if (_scans.isEmpty) return '-';
    final counts = <String, int>{};
    for (final s in _scans) {
      counts[s.skinType] = (counts[s.skinType] ?? 0) + 1;
    }
    final sorted = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return sorted.first.key;
  }

  double _averageConfidence() {
    if (_scans.isEmpty) return 0;
    final sum = _scans.fold<double>(0, (acc, s) => acc + s.confidence);
    return sum / _scans.length;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.cream,
      appBar: AppBar(
        title: Text(
          context.tr('Scan Progress', 'Kemajuan Imbasan'),
          style: AppTheme.editorial(23),
        ),
        actions: [
          const LanguageToggle(),
          const SizedBox(width: 6),
          GlassCircleButton(
            tooltip: context.tr('Refresh', 'Segar semula'),
            size: 36,
            icon: Icons.refresh_rounded,
            onTap: _loadScans,
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: VerdiktAuraBackdrop(child: _buildBody(context)),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return EmptyState(
        icon: Icons.error_outline,
        title: context.tr('Unable to Load History', 'Gagal Memuatkan Sejarah'),
        message: _error!,
        actionLabel: context.tr('Try Again', 'Cuba Lagi'),
        onAction: _loadScans,
      );
    }

    if (_scans.isEmpty) {
      return EmptyState(
        icon: Icons.insights_rounded,
        title: context.tr('No Scan History Yet', 'Tiada Rekod Imbasan Lagi'),
        message: context.tr(
          'Take your first AI facial scan in the Scan tab to track confidence trends and skin-type consistency over time.',
          'Ambil imbasan muka AI pertama anda di tab Imbas untuk melihat graf trend keyakinan dan sejarah kulit.',
        ),
      );
    }

    final dominant = SkinTypeStyle.of(_mostFrequentSkinType());
    final avgConf = _averageConfidence();

    // Distribution counts
    final dist = <String, int>{};
    for (final s in _scans) {
      dist[s.skinType] = (dist[s.skinType] ?? 0) + 1;
    }

    return RefreshIndicator(
      onRefresh: _loadScans,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
        children: [
          // SUMMARY METRICS
          FadeSlideIn(
            index: 0,
            child: Row(
              children: [
                Expanded(
                  child: _statCard(
                    label: context.tr('TOTAL SCANS', 'JUMLAH'),
                    value: '${_scans.length}',
                    icon: Icons.camera_alt_outlined,
                    color: AppTheme.plum,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _statCard(
                    label: context.tr('MOST COMMON', 'PALING KERAP'),
                    value: context.tr(dominant.en, dominant.ms),
                    icon: dominant.icon,
                    color: dominant.color,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _statCard(
                    label: context.tr('AVG CONF.', 'PURATA AI'),
                    value: '${avgConf.toStringAsFixed(0)}%',
                    icon: Icons.auto_graph_rounded,
                    color: AppTheme.success,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // CONFIDENCE TREND CHART
          if (_scans.length >= 2) ...[
            FadeSlideIn(
              index: 1,
              child: _buildTrendChart(context),
            ),
            const SizedBox(height: 16),
          ],

          // DISTRIBUTION CHIPS
          FadeSlideIn(
            index: 2,
            child: SoftCard(
              padding: const EdgeInsets.all(15),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr(
                      'Skin-Type Distribution',
                      'Taburan Jenis Kulit',
                    ),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14.5,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: dist.entries.map((e) {
                      final st = SkinTypeStyle.of(e.key);
                      return TagChip(
                        label: '${context.tr(st.en, st.ms)}: ${e.value}',
                        color: st.color,
                        icon: st.icon,
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // ACTIVE SCAN SELECTION BANNER
          FadeSlideIn(
            index: 3,
            child: SoftCard(
              padding: const EdgeInsets.all(14),
              gradient: AppTheme.softGradient,
              child: Row(
                children: [
                  const Icon(Icons.auto_awesome, color: AppTheme.plum),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.tr(
                            'Active Recommendation Scan',
                            'Imbasan Aktif untuk Cadangan',
                          ),
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _selectedScanKey == null
                              ? context.tr(
                                  'None selected — Discover uses your Skin Quiz only.',
                                  'Tiada dipilih — tab Produk hanya guna Kuiz Kulit.',
                                )
                              : context.tr(
                                  'Selected scan is linked to Discover ranking.',
                                  'Imbasan terpilih dihubungkan ke susunan Produk.',
                                ),
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_selectedScanKey != null)
                    IconButton(
                      tooltip: context.tr('Clear selection', 'Batal pilihan'),
                      onPressed: () async {
                        final msg = context.tr(
                          'Cleared selected AI scan.',
                          'Pilihan imbasan AI dibatalkan.',
                        );
                        final messenger = ScaffoldMessenger.of(context);
                        await _storage.clearSelectedScan();
                        if (!mounted) return;
                        setState(() => _selectedScanKey = null);
                        messenger.showSnackBar(
                          SnackBar(content: Text(msg)),
                        );
                      },
                      icon: const Icon(Icons.close_rounded, size: 20),
                    ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 18),
          SectionHeader(
            title: context.tr(
              'Timeline (${_scans.length})',
              'Garis Masa (${_scans.length})',
            ),
          ),
          ...List.generate(
            _scans.length,
            (i) => FadeSlideIn(
              index: (i + 3).clamp(0, 8),
              child: _buildScanCard(context, _scans[i]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statCard({
    required String label,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return SoftCard(
      padding: const EdgeInsets.all(13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 19, color: color),
          const SizedBox(height: 8),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.7,
              color: AppTheme.muted,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: AppTheme.ink,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTrendChart(BuildContext context) {
    // Oldest -> Newest (up to last 10 scans)
    final chronological = _scans.reversed.toList();
    final recent = chronological.length > 10
        ? chronological.sublist(chronological.length - 10)
        : chronological;

    final spots = List.generate(
      recent.length,
      (i) => FlSpot(i.toDouble(), recent[i].confidence.clamp(0, 100)),
    );

    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  context.tr(
                    'AI Confidence Trend',
                    'Graf Trend Keyakinan AI',
                  ),
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              TagChip(
                label: context.tr('80% AI Threshold', 'Ambang 80% AI'),
                color: AppTheme.success,
              ),
            ],
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 170,
            child: LineChart(
              LineChartData(
                minY: 0,
                maxY: 100,
                gridData: const FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: 25,
                ),
                borderData: FlBorderData(show: false),
                extraLinesData: ExtraLinesData(
                  horizontalLines: [
                    HorizontalLine(
                      y: 80,
                      color: AppTheme.success.withValues(alpha: 0.65),
                      strokeWidth: 1.5,
                      dashArray: [6, 4],
                    ),
                  ],
                ),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 34,
                      interval: 25,
                      getTitlesWidget: (value, _) => Text(
                        '${value.toInt()}%',
                        style: const TextStyle(
                          fontSize: 10,
                          color: AppTheme.muted,
                        ),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: 1,
                      getTitlesWidget: (value, _) {
                        final idx = value.toInt();
                        if (idx < 0 || idx >= recent.length) {
                          return const SizedBox.shrink();
                        }
                        final d = recent[idx].scannedAt.toLocal();
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            '${d.day}/${d.month}',
                            style: const TextStyle(
                              fontSize: 10,
                              color: AppTheme.muted,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                lineBarsData: [
                  LineChartBarData(
                    spots: spots,
                    isCurved: true,
                    preventCurveOverShooting: true,
                    color: AppTheme.plum,
                    barWidth: 3,
                    dotData: const FlDotData(show: true),
                    belowBarData: BarAreaData(
                      show: true,
                      color: AppTheme.plum.withValues(alpha: 0.10),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScanCard(BuildContext context, ScanRecord record) {
    final isSelected = _selectedScanKey == _storage.scanKey(record);
    final isEligible = record.confidence >= 80;
    final style = SkinTypeStyle.of(record.skinType);

    return SoftCard(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(15),
      border: isSelected
          ? Border.all(color: AppTheme.plum, width: 1.6)
          : null,
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: SizedBox(
                  width: 78,
                  height: 94,
                  child: PlatformScanImage(
                    imagePath: record.imagePath,
                    fit: BoxFit.cover,
                    fallback: Container(
                      color: style.tint,
                      child: Icon(
                        style.icon,
                        color: style.color,
                        size: 30,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr('${style.en} Skin', 'Kulit ${style.ms}'),
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: style.color,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${context.tr('Confidence', 'Keyakinan')}: ${record.confidence.toStringAsFixed(2)}%',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _formatDate(record.scannedAt),
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppTheme.muted,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        if (isSelected)
                          TagChip(
                            label: context.tr('Active', 'Aktif'),
                            color: AppTheme.plum,
                            filled: true,
                          ),
                        TagChip(
                          label: isEligible
                              ? context.tr('AI Eligible ≥80%', 'Layak AI ≥80%')
                              : context.tr('Quiz Only (<80%)', 'Kuiz Sahaja (<80%)'),
                          color:
                              isEligible ? AppTheme.success : AppTheme.warning,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: context.tr('Delete scan', 'Padam imbasan'),
                onPressed: () => _deleteScan(record),
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  color: AppTheme.danger,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: isSelected
                ? OutlinedButton.icon(
                    onPressed: null,
                    icon: const Icon(Icons.check_circle_outline, size: 17),
                    label: Text(
                      context.tr(
                        'Selected for Recommendations',
                        'Dipilih untuk Cadangan Produk',
                      ),
                    ),
                  )
                : OutlinedButton.icon(
                    onPressed: () => _selectScan(record),
                    icon: const Icon(Icons.auto_awesome, size: 17),
                    label: Text(
                      context.tr(
                        'Use for Recommendations',
                        'Guna untuk Cadangan Produk',
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
