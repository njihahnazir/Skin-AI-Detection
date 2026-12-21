import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/l10n/app_language.dart';
import '../../core/theme/app_theme.dart';
import '../../models/product.dart';
import '../../services/guest_profile_storage.dart';
import '../../services/product_data_service.dart';
import '../../services/questionnaire_storage.dart';
import '../../services/scan_history_storage.dart';
import '../../services/skin_assistant_service.dart';

class _ChatMsg {
  final bool isUser;
  final String text;
  final bool isGuardrail;
  final List<String> chips;

  const _ChatMsg({
    required this.isUser,
    required this.text,
    this.isGuardrail = false,
    this.chips = const [],
  });
}

/// Interactive Guardrailed Bilingual AI Skincare Advisor Bottom Sheet.
class SkinAssistantSheet extends StatefulWidget {
  const SkinAssistantSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const SkinAssistantSheet(),
    );
  }

  @override
  State<SkinAssistantSheet> createState() => _SkinAssistantSheetState();
}

class _SkinAssistantSheetState extends State<SkinAssistantSheet> {
  final TextEditingController _input = TextEditingController();
  final ScrollController _scroll = ScrollController();

  final List<_ChatMsg> _messages = [];
  List<Product> _products = const [];
  Map<String, dynamic>? _answers;
  ScanRecord? _activeScan;
  GuestProfile? _guest;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _loadContext();
  }

  Future<void> _loadContext() async {
    final products = await ProductDataService().loadProducts();
    final answers = await QuestionnaireStorage.loadAnswers();
    final guest = await GuestProfileStorage.load();
    final scanStorage = ScanHistoryStorage();
    final scans = await scanStorage.getScans();
    final selectedKey = await scanStorage.getSelectedScanKey();
    ScanRecord? active;
    if (selectedKey != null) {
      for (final s in scans) {
        if (scanStorage.scanKey(s) == selectedKey) {
          active = s;
          break;
        }
      }
    }
    active ??= scans.isNotEmpty ? scans.first : null;

    if (!mounted) return;
    final isMalay = context.isMalay;
    final name =
        (guest?.nickname.isNotEmpty == true && guest!.nickname != 'Guest')
            ? ', ${guest.nickname}'
            : '';

    setState(() {
      _products = products;
      _answers = answers;
      _activeScan = active;
      _guest = guest;
      _loaded = true;
      _messages.add(
        _ChatMsg(
          isUser: false,
          text: isMalay
              ? 'Hai$name! Saya Penasihat SkinAI (100% luar talian & terkawal). Tanya saya tentang padanan produk Watsons, ramuan INCI, bajet, rutin AM/PM atau privasi AI 80%.'
              : 'Hi$name! I\'m your SkinAI Advisor (100% offline & guardrailed). Ask me about Watsons product matches, INCI ingredients, budget picks, AM/PM routines, or our 80% AI safety gate.',
          chips: isMalay
              ? [
                  'Cadangkan produk untuk saya',
                  'Pencuci bawah RM30',
                  'Boleh campur Retinol & AHA?',
                  'Bina rutin AM/PM saya',
                  'Bagaimana privasi & AI 80%?',
                ]
              : [
                  'Recommend for my skin',
                  'Cleanser under RM30',
                  'Can I mix Retinol & AHA?',
                  'Build my AM/PM routine',
                  'How does the 80% AI gate work?',
                ],
        ),
      );
    });
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _send(String rawText) {
    final text = rawText.trim();
    if (text.isEmpty || !_loaded) return;
    HapticFeedback.selectionClick();
    _input.clear();

    final reply = SkinAssistantService.respond(
      query: text,
      isMalay: context.isMalay,
      products: _products,
      answers: _answers,
      activeScan: _activeScan,
      guest: _guest,
    );

    setState(() {
      _messages.add(_ChatMsg(isUser: true, text: text));
      _messages.add(
        _ChatMsg(
          isUser: false,
          text: reply.text,
          isGuardrail: reply.isGuardrailRefusal,
          chips: reply.followUpChips,
        ),
      );
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent + 120,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final height = MediaQuery.of(context).size.height * 0.82;

    return Container(
      height: height,
      padding: EdgeInsets.only(bottom: bottomInset),
      decoration: const BoxDecoration(
        color: AppTheme.cream,
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      child: Column(
        children: [
          // HEADER
          Container(
            padding: const EdgeInsets.fromLTRB(20, 14, 14, 14),
            decoration: const BoxDecoration(
              gradient: AppTheme.heroGradient,
              borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
            ),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.auto_awesome_rounded,
                    color: Colors.white,
                    size: 23,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr('SkinAI Skincare Advisor', 'Penasihat Skincare SkinAI'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        context.tr(
                          'Offline • Grounded in Watsons MY & INCI Safety',
                          'Luar Talian • Berasaskan Data Watsons MY & INCI',
                        ),
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                ),
              ],
            ),
          ),

          // MESSAGES
          Expanded(
            child: !_loaded
                ? const Center(child: CircularProgressIndicator())
                : ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                    itemCount: _messages.length,
                    itemBuilder: (context, idx) {
                      final m = _messages[idx];
                      return Column(
                        crossAxisAlignment: m.isUser
                            ? CrossAxisAlignment.end
                            : CrossAxisAlignment.start,
                        children: [
                          Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 11,
                            ),
                            constraints: BoxConstraints(
                              maxWidth:
                                  MediaQuery.of(context).size.width * 0.80,
                            ),
                            decoration: BoxDecoration(
                              color: m.isUser
                                  ? AppTheme.plum
                                  : (m.isGuardrail
                                      ? const Color(0xFFFFF4EE)
                                      : Colors.white),
                              borderRadius: BorderRadius.circular(18),
                              border: m.isGuardrail
                                  ? Border.all(
                                      color:
                                          AppTheme.warning.withValues(alpha: 0.6),
                                    )
                                  : null,
                              boxShadow: AppTheme.softShadow,
                            ),
                            child: Text(
                              m.text,
                              style: TextStyle(
                                color: m.isUser ? Colors.white : AppTheme.ink,
                                fontSize: 13.5,
                                height: 1.45,
                                fontWeight: m.isUser
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                          if (m.chips.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Wrap(
                                spacing: 7,
                                runSpacing: 7,
                                children: m.chips
                                    .map(
                                      (chip) => ActionChip(
                                        label: Text(
                                          chip,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: AppTheme.plum,
                                          ),
                                        ),
                                        backgroundColor: Colors.white,
                                        side: BorderSide(
                                          color: AppTheme.plum
                                              .withValues(alpha: 0.28),
                                        ),
                                        onPressed: () => _send(chip),
                                      ),
                                    )
                                    .toList(),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
          ),

          // INPUT BAR
          Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 16),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: AppTheme.divider)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _input,
                    textInputAction: TextInputAction.send,
                    onSubmitted: _send,
                    decoration: InputDecoration(
                      hintText: context.tr(
                        'Ask about ingredients, routine or RM budget...',
                        'Tanya tentang ramuan, rutin atau bajet RM...',
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  decoration: const BoxDecoration(
                    gradient: AppTheme.heroGradient,
                    shape: BoxShape.circle,
                  ),
                  child: IconButton(
                    onPressed: () => _send(_input.text),
                    icon: const Icon(
                      Icons.send_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
