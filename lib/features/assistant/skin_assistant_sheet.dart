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
import 'floating_skinbot.dart';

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

/// Interactive Guardrailed Bilingual Multi-Turn AI Skincare Advisor Bottom Sheet.
/// Powered by SkinAI's curated 36-topic Skincare Knowledge Base + 356 Watsons MY
/// product catalogue & INCI safety engine (zero developer API setup needed).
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
  bool _isTyping = false;

  @override
  void initState() {
    super.initState();
    _loadContext();
  }

  Future<void> _loadContext() async {
    await SkinAssistantService.ensureKnowledgeBaseLoaded();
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
              ? 'Hai$name! Saya Penasihat Skincare SkinAI. Awak boleh berbual panjang dengan saya tentang cara jaga kulit (berminyak, kering, jerawat, kusam), semak ramuan INCI, tanya langkah seterusnya, atau cari produk Watsons Malaysia ikut bajet RM!'
              : 'Hi$name! I\'m your SkinAI Skincare Advisor. Chat with me naturally about how to care for your skin (oily, dry, acne, redness, dullness), INCI ingredients, follow-up steps, or Watsons Malaysia picks within your RM budget!',
          chips: isMalay
              ? [
                  'Cara jaga kulit berminyak',
                  'Muka saya kemerahan',
                  'Boleh campur Retinol & AHA?',
                  'Bina rutin AM/PM saya',
                  'Turutan pakai skincare',
                ]
              : [
                  'How to care for oily skin',
                  'My face feels red',
                  'Can I mix Retinol & AHA?',
                  'Build my AM/PM routine',
                  'Correct skincare order',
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

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent + 160,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _send(String rawText) async {
    final text = rawText.trim();
    if (text.isEmpty || !_loaded || _isTyping) return;
    HapticFeedback.selectionClick();
    _input.clear();

    final history = _messages
        .map((m) => AssistantTurn(isUser: m.isUser, text: m.text))
        .toList();

    setState(() {
      _messages.add(_ChatMsg(isUser: true, text: text));
      _isTyping = true;
    });
    _scrollToBottom();

    final reply = await SkinAssistantService.respondSmart(
      query: text,
      isMalay: context.isMalay,
      products: _products,
      history: history,
      answers: _answers,
      activeScan: _activeScan,
      guest: _guest,
    );

    if (!mounted) return;
    setState(() {
      _isTyping = false;
      _messages.add(
        _ChatMsg(
          isUser: false,
          text: reply.text,
          isGuardrail: reply.isGuardrailRefusal,
          chips: reply.followUpChips,
        ),
      );
    });
    _scrollToBottom();
  }

  /// Renders clean RichText supporting `**bold**` and `*italic*` spans inside
  /// chat bubbles so users never see raw markdown asterisks.
  Widget _buildFormattedChatText(String raw, TextStyle baseStyle) {
    final spans = <TextSpan>[];
    final pattern = RegExp(r'\*\*(.+?)\*\*|\*([^*]+?)\*');
    int lastEnd = 0;
    for (final m in pattern.allMatches(raw)) {
      if (m.start > lastEnd) {
        spans.add(TextSpan(text: raw.substring(lastEnd, m.start)));
      }
      if (m.group(1) != null) {
        spans.add(
          TextSpan(
            text: m.group(1),
            style: baseStyle.copyWith(fontWeight: FontWeight.w800),
          ),
        );
      } else if (m.group(2) != null) {
        spans.add(
          TextSpan(
            text: m.group(2),
            style: baseStyle.copyWith(fontStyle: FontStyle.italic),
          ),
        );
      }
      lastEnd = m.end;
    }
    if (lastEnd < raw.length) {
      spans.add(TextSpan(text: raw.substring(lastEnd)));
    }
    return RichText(
      text: TextSpan(style: baseStyle, children: spans),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final height = MediaQuery.of(context).size.height * 0.84;

    return Container(
      height: height,
      padding: EdgeInsets.only(bottom: bottomInset),
      decoration: const BoxDecoration(
        color: AppTheme.cream,
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      child: Column(
        children: [
          // CLEAN HEADER (No developer Gemini API key settings icon!)
          Container(
            padding: const EdgeInsets.fromLTRB(20, 14, 10, 14),
            decoration: const BoxDecoration(
              gradient: AppTheme.heroGradient,
              borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
            ),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.28),
                    ),
                  ),
                  alignment: Alignment.center,
                  child: const SkinBotAvatar(size: 40),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr(
                          'SkinAI Skincare Advisor',
                          'Penasihat Skincare SkinAI',
                        ),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        context.tr(
                          'Smart Skincare Knowledge • 356 Watsons MY & INCI',
                          'Pengetahuan Skincare AI • 356 Produk Watsons MY',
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
                    itemCount: _messages.length + (_isTyping ? 1 : 0),
                    itemBuilder: (context, idx) {
                      if (_isTyping && idx == _messages.length) {
                        return Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(18),
                              boxShadow: AppTheme.softShadow,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  context.tr(
                                    'Thinking...',
                                    'Sedang berfikir...',
                                  ),
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: AppTheme.muted,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }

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
                                  MediaQuery.of(context).size.width * 0.82,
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
                                      color: AppTheme.warning
                                          .withValues(alpha: 0.6),
                                    )
                                  : null,
                              boxShadow: AppTheme.softShadow,
                            ),
                            child: _buildFormattedChatText(
                              m.text,
                              TextStyle(
                                color: m.isUser ? Colors.white : AppTheme.ink,
                                fontSize: 13.5,
                                height: 1.46,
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
                        'Chat naturally in EN or BM about your skin...',
                        'Tanya apa saja tentang kulit, rutin atau bajet RM...',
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
                    onPressed: _isTyping ? null : () => _send(_input.text),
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
