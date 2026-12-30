import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/l10n/app_language.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';
import '../../core/widgets/liquid_glass_shader.dart';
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
/// Powered by Skin Atelier's curated 36-topic Skincare Knowledge Base + 1,162 Watsons MY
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
  static const Color _inkDark = Color(0xFF142117);
  static const Color _mutedOlive = Color(0xFF4E6251);
  static const Color _emeraldBtn = Color(0xFF1C3A23);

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
              ? 'Hai$name. Saya Penasihat Skincare Skin Atelier. Anda boleh bertanya tentang penjagaan kulit (berminyak, kering, jerawat, kusam), semak ramuan INCI, susunan rutin, atau cadangan produk Watsons Malaysia mengikut bajet RM.'
              : 'Hi$name. I am your Skin Atelier Skincare Advisor. Ask me about daily care for oily, dry, acne-prone, or sensitive skin, INCI ingredients, routine order, or Watsons Malaysia picks within your RM budget.',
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
    final height = MediaQuery.of(context).size.height * 0.86;

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
      child: BackdropFilter(
        filter: LiquidGlassShaderEngine.buildBackdropFilter(
          blurSigma: 28,
          radius: 30,
        ),
        child: Container(
          height: height,
          padding: EdgeInsets.only(bottom: bottomInset),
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
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: _inkDark.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),

              // CLEAN EDITORIAL HEADER WITH SKINBOT AVATAR (No developer API key settings)
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 14, 12),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        gradient: AppTheme.emeraldGlassGradient,
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.72),
                        ),
                      ),
                      alignment: Alignment.center,
                      child: const SkinBotAvatar(size: 38),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.tr(
                              'Skin Atelier Advisor',
                              'Penasihat Skin Atelier',
                            ),
                            style: AppTheme.editorial(21, color: _inkDark),
                          ),
                          Text(
                            context.tr(
                              '${_products.isNotEmpty ? _products.length : 1162} Watsons MY products · INCI guidance',
                              '${_products.isNotEmpty ? _products.length : 1162} produk Watsons MY · panduan INCI',
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: _mutedOlive,
                              fontSize: 11.8,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    GlassCircleButton(
                      icon: Icons.close_rounded,
                      size: 34,
                      tooltip: context.tr('Close', 'Tutup'),
                      onTap: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
              Divider(
                height: 1,
                color: _emeraldBtn.withValues(alpha: 0.10),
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
                                  color: Colors.white.withValues(alpha: 0.82),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.94),
                                  ),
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
                                        fontSize: 12.4,
                                        color: _mutedOlive,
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
                                  horizontal: 15,
                                  vertical: 12,
                                ),
                                constraints: BoxConstraints(
                                  maxWidth:
                                      MediaQuery.of(context).size.width * 0.82,
                                ),
                                decoration: BoxDecoration(
                                  color: m.isUser
                                      ? _emeraldBtn
                                      : (m.isGuardrail
                                          ? const Color(0xFFFFF5EC)
                                          : Colors.white
                                              .withValues(alpha: 0.82)),
                                  borderRadius: BorderRadius.only(
                                    topLeft: const Radius.circular(20),
                                    topRight: const Radius.circular(20),
                                    bottomLeft: Radius.circular(
                                      m.isUser ? 20 : 6,
                                    ),
                                    bottomRight: Radius.circular(
                                      m.isUser ? 6 : 20,
                                    ),
                                  ),
                                  border: m.isUser
                                      ? null
                                      : Border.all(
                                          color: m.isGuardrail
                                              ? AppTheme.warning
                                                  .withValues(alpha: 0.50)
                                              : Colors.white
                                                  .withValues(alpha: 0.94),
                                        ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: _inkDark.withValues(alpha: 0.04),
                                      blurRadius: 12,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: _buildFormattedChatText(
                                  m.text,
                                  TextStyle(
                                    color: m.isUser ? Colors.white : _inkDark,
                                    fontSize: 13.4,
                                    height: 1.48,
                                    fontWeight: m.isUser
                                        ? FontWeight.w600
                                        : FontWeight.w500,
                                  ),
                                ),
                              ),
                              if (m.chips.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: Wrap(
                                    spacing: 7,
                                    runSpacing: 7,
                                    children: m.chips
                                        .map(
                                          (chip) => Pressable(
                                            onTap: () => _send(chip),
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 13,
                                                vertical: 8,
                                              ),
                                              decoration: BoxDecoration(
                                                color: Colors.white
                                                    .withValues(alpha: 0.78),
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                                border: Border.all(
                                                  color: _emeraldBtn
                                                      .withValues(alpha: 0.16),
                                                ),
                                              ),
                                              child: Text(
                                                chip,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w700,
                                                  color: _emeraldBtn,
                                                ),
                                              ),
                                            ),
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
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.62),
                  border: Border(
                    top: BorderSide(
                      color: _emeraldBtn.withValues(alpha: 0.10),
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _input,
                        textInputAction: TextInputAction.send,
                        onSubmitted: _send,
                        style: const TextStyle(
                          fontSize: 13.5,
                          color: _inkDark,
                          fontWeight: FontWeight.w500,
                        ),
                        decoration: InputDecoration(
                          hintText: context.tr(
                            'Ask in EN or BM about your skin...',
                            'Tanya apa saja tentang kulit atau bajet RM...',
                          ),
                          filled: true,
                          fillColor: Colors.white.withValues(alpha: 0.90),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(999),
                            borderSide: BorderSide(
                              color: _emeraldBtn.withValues(alpha: 0.14),
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(999),
                            borderSide: BorderSide(
                              color: _emeraldBtn.withValues(alpha: 0.14),
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(999),
                            borderSide: const BorderSide(
                              color: _emeraldBtn,
                              width: 1.3,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Pressable(
                      onTap: _isTyping ? null : () => _send(_input.text),
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: const BoxDecoration(
                          color: _emeraldBtn,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: const Icon(
                          Icons.arrow_upward_rounded,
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
        ),
      ),
    );
  }
}
