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
  final bool poweredByGemini;
  final List<String> chips;

  const _ChatMsg({
    required this.isUser,
    required this.text,
    this.isGuardrail = false,
    this.poweredByGemini = false,
    this.chips = const [],
  });
}

/// Interactive Guardrailed Bilingual AI Skincare Advisor Bottom Sheet.
/// Supports instant Offline Smart NLU + optional Live Gemini 2.5 Flash LLM mode.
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
  bool _hasGeminiKey = false;

  @override
  void initState() {
    super.initState();
    _loadContext();
  }

  Future<void> _loadContext() async {
    final products = await ProductDataService().loadProducts();
    final answers = await QuestionnaireStorage.loadAnswers();
    final guest = await GuestProfileStorage.load();
    final geminiKey = await SkinAssistantService.loadGeminiApiKey();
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
      _hasGeminiKey = geminiKey != null && geminiKey.isNotEmpty;
      _loaded = true;
      _messages.add(
        _ChatMsg(
          isUser: false,
          text: isMalay
              ? 'Hai$name! Saya Penasihat Skincare SkinAI. Anda boleh berbual santai tentang kulit anda (kering, berminyak, kemerahan, kusam), semak ramuan INCI, tanya turutan skincare, atau cari produk Watsons Malaysia mengikut bajet RM!'
              : 'Hi$name! I\'m your SkinAI Skincare Advisor. Chat with me naturally about your skin (dry, oily, red, dull), INCI ingredients, skincare order, active layering, or Watsons Malaysia picks within your RM budget!',
          chips: isMalay
              ? [
                  'Cadangkan produk untuk saya',
                  'Muka saya kemerahan',
                  'Boleh campur Retinol & AHA?',
                  'Bina rutin AM/PM saya',
                  'Turutan pakai skincare',
                ]
              : [
                  'Recommend for my skin',
                  'My face feels red',
                  'Can I mix Retinol & AHA?',
                  'Build my AM/PM routine',
                  'Correct skincare order',
                ],
        ),
      );
    });
  }

  Future<void> _openAiEngineSettings() async {
    final existing = await SkinAssistantService.loadGeminiApiKey() ?? '';
    if (!mounted) return;
    final controller = TextEditingController(text: existing);

    final saved = await showDialog<String?>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.auto_awesome_rounded, color: AppTheme.plum, size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                context.tr('Live Gemini AI Mode', 'Mod AI Gemini Langsung'),
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.tr(
                'Optional: Paste a free Google AI Studio Gemini API key to enable full generative LLM conversation (grounded in all 356 Watsons products). Leave empty to use SkinAI\'s 100% offline Conversational NLU engine.',
                'Pilihan: Tampal kunci API Gemini (percuma dari Google AI Studio) untuk mod perbualan LLM penuh berasaskan 356 produk Watsons. Biarkan kosong untuk guna enjin NLU luar talian 100%.',
              ),
              style: const TextStyle(fontSize: 12.5, color: AppTheme.muted, height: 1.45),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              obscureText: true,
              decoration: InputDecoration(
                labelText: 'Gemini API Key (AIza...)',
                hintText: context.tr('Stored only on this device', 'Disimpan pada peranti ini sahaja'),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ],
        ),
        actions: [
          if (existing.isNotEmpty)
            TextButton(
              onPressed: () => Navigator.pop(ctx, ''),
              child: Text(
                context.tr('Use Offline Mode', 'Guna Mod Luar Talian'),
                style: const TextStyle(color: AppTheme.danger),
              ),
            ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, null),
            child: Text(context.tr('Cancel', 'Batal')),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: Text(context.tr('Save', 'Simpan')),
          ),
        ],
      ),
    );

    if (saved == null || !mounted) return;
    await SkinAssistantService.saveGeminiApiKey(saved);
    if (!mounted) return;
    setState(() => _hasGeminiKey = saved.isNotEmpty);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          saved.isNotEmpty
              ? context.tr(
                  'Live Gemini 2.5 Flash AI enabled for this device!',
                  'AI Gemini 2.5 Flash diaktifkan untuk peranti ini!',
                )
              : context.tr(
                  'Switched to 100% Offline Smart NLU mode.',
                  'Bertukar ke mod NLU Pintar Luar Talian 100%.',
                ),
        ),
      ),
    );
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
          _scroll.position.maxScrollExtent + 140,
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
          poweredByGemini: reply.poweredByGemini,
          chips: reply.followUpChips,
        ),
      );
    });
    _scrollToBottom();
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
          // HEADER
          Container(
            padding: const EdgeInsets.fromLTRB(20, 14, 10, 14),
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
                        _hasGeminiKey
                            ? context.tr(
                                'Live Gemini AI • Grounded in 356 Watsons MY',
                                'AI Gemini Langsung • 356 Produk Watsons MY',
                              )
                            : context.tr(
                                'Smart Skincare NLU • 356 Watsons MY & INCI',
                                'NLU Skincare Pintar • 356 Produk Watsons MY',
                              ),
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
                Tooltip(
                  message: context.tr('Configure Live Gemini AI Key', 'Tetapkan Kunci AI Gemini'),
                  child: IconButton(
                    onPressed: _openAiEngineSettings,
                    icon: Icon(
                      _hasGeminiKey ? Icons.bolt_rounded : Icons.tune_rounded,
                      color: _hasGeminiKey ? const Color(0xFFFFE082) : Colors.white,
                      size: 21,
                    ),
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
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  context.tr('Thinking...', 'Sedang berfikir...'),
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
                        'Chat naturally about your skin, routine or RM budget...',
                        'Tanya apa saja tentang kulit, ramuan atau bajet RM...',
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
