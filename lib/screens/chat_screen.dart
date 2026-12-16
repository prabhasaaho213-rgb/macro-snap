import '../services/privacy_choices.dart';
import '../widgets/localized_text.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/theme.dart';
import '../models/diet_profile.dart';
import '../ui/stitch/stitch_tokens.dart';
import '../services/guru_service.dart';
import '../services/meal_store.dart';
import 'subscription_screen.dart';

enum _Role { user, assistant }

class _ChatMessage {
  final _Role role;
  final String text;

  /// A canned system bubble (the offline notice, the Pro-gate notice) is
  /// displayed but never remembered: it is not part of the real
  /// conversation and must not be replayed to the backend as history.
  final bool persist;
  const _ChatMessage({
    required this.role,
    required this.text,
    this.persist = true,
  });
}

/// In-app nutrition assistant "Guru", opened from the Home screen's floating
/// button. It answers food / nutrition / protein questions — about the user's
/// own logged day (via the snapshot [GuruService] attaches) as well as general
/// nutrition — but nothing else: the restriction is enforced by the backend's
/// system instruction, so it holds no matter how the user phrases a request.
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  String get _greeting {
    final name = userNameNotifier.value.trim();
    return 'Hi${name.isEmpty ? '' : ' $name'}! I’m Guru, your MacroSnap '
        'nutrition assistant. Ask me about your logged meals, protein targets, '
        'or quick food swaps.';
  }

  final _input = TextEditingController();
  final _scroll = ScrollController();
  final List<_ChatMessage> _messages = [];
  bool _busy = false;
  String? _failedMessage;

  /// Restored from [GuruService.loadChatHistory] on open, so a later re-open
  /// continues the last conversation instead of starting blank. Async, and
  /// set before any reply is handled (see initState/_restore).
  bool _restored = false;

  /// Set when the backend answered 403 `pro_required`. The composer is then
  /// replaced by the upgrade card — no further turn can be sent.
  bool _proRequired = false;

  @override
  void initState() {
    super.initState();
    _messages.add(_ChatMessage(role: _Role.assistant, text: _greeting));
    unawaited(_restore());
  }

  /// Restores the last saved conversation (this account only) after the
  /// greeting. Older transcript first, so the chat scrolls like it played.
  Future<void> _restore() async {
    try {
      final saved = await GuruService.loadChatHistory();
      if (!mounted) return;
      setState(() {
        _restored = true;
        for (final m in saved) {
          _messages.add(
            _ChatMessage(
              role: m['role'] == 'user' ? _Role.user : _Role.assistant,
              text: m['text'] ?? '',
            ),
          );
        }
      });
      if (saved.isNotEmpty) _scrollToEnd();
    } catch (_) {
      if (mounted) setState(() => _restored = true);
    }
  }

  /// The stored part of the conversation: every real turn, without the
  /// greeting and without canned system bubbles.
  List<Map<String, String>> get _transcript => [
    for (final m in _messages.skip(1))
      if (m.persist)
        {'role': m.role == _Role.user ? 'user' : 'model', 'text': m.text},
  ];

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send(String raw, {bool retry = false}) async {
    final text = raw.trim();
    if (text.isEmpty || _busy || !_restored) return;
    if (!await PrivacyChoices.ensureAssistantConsent(context) || !mounted || _busy) return;
    unawaited(HapticFeedback.lightImpact());
    if (!retry) _input.clear();
    setState(() {
      if (retry && _failedMessage == text) {
        _messages.removeRange(_messages.length - 2, _messages.length);
      }
      _failedMessage = null;
      _messages.add(_ChatMessage(role: _Role.user, text: text));
      _busy = true;
    });
    _scrollToEnd();
    try {
      // Everything before the current message is context; the opening
      // greeting is not part of the conversation. The newest turn (the
      // message the user just sent) is also dropped — it travels as
      // `message` itself.
      final transcript = _transcript;
      final history = transcript.length <= 1
          ? <Map<String, String>>[]
          : transcript.sublist(0, transcript.length - 1);
      // GuruService attaches the personalized snapshot of this user's day
      // (meals, macro totals, targets, habits, water) to the request.
      final data = await GuruService.send(message: text, history: history);
      // A non-2xx body carries `message` (the human-readable line, e.g. the 429
      // rate-limit text) and, failing that, `error` (a machine code). Prefer
      // the message so the user never reads a bare code like `rate_limited`.
      final reply = data['reply'];
      if (!mounted) return;
      if (reply is! String || reply.trim().isEmpty) {
        _showSendFailure(
          text,
          data['message']?.toString() ??
              data['error']?.toString() ??
              'Guru couldn’t reply. Try again.',
        );
      } else {
        setState(() {
          _messages.add(_ChatMessage(role: _Role.assistant, text: reply));
          _busy = false;
        });
        await GuruService.saveChatHistory(_transcript);
      }
    } on GuruProRequiredException catch (e) {
      // The Pro gate closed on us mid-conversation (e.g. the free plan just
      // expired). Explain it in the thread and lock the composer.
      if (mounted) {
        setState(() {
          _messages.add(
            _ChatMessage(
              role: _Role.assistant,
              text: e.message,
              persist: false,
            ),
          );
          _proRequired = true;
          _busy = false;
        });
      }
      _scrollToEnd();
      return;
    } catch (_) {
      if (mounted && _busy) {
        _showSendFailure(
          text,
          'Guru couldn’t reply. Check your connection and try again.',
        );
      }
    }
    _scrollToEnd();
  }

  void _showSendFailure(String message, String detail) {
    setState(() {
      _messages[_messages.length - 1] = _ChatMessage(
        role: _Role.user,
        text: message,
        persist: false,
      );
      _messages.add(
        _ChatMessage(role: _Role.assistant, text: detail, persist: false),
      );
      _failedMessage = message;
      _busy = false;
    });
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent + 140,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final showSuggestions = _restored && !_proRequired && !_busy;
    return Scaffold(
      backgroundColor: StitchTokens.surface,
      body: Column(
        children: [
          _buildHeader(),
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              itemCount: _messages.length + (_busy ? 1 : 0) + 1,
              itemBuilder: (context, i) {
                if (i == 0) {
                  return _buildDailyPill();
                }
                if (i > _messages.length) return const _TypingBubble();
                return _ChatBubble(message: _messages[i - 1]);
              },
            ),
          ),
          if (showSuggestions) _buildSuggestions(),
          if (_failedMessage case final failed?)
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: StitchTokens.pageMargin,
                ),
                child: TextButton.icon(
                  onPressed: () => _send(failed, retry: true),
                  icon: const Icon(Icons.refresh_rounded),
                  label: const LocalizedText(AppText.uiResend1f9484),
                ),
              ),
            ),
          _proRequired
              ? _buildUpsellBar()
              : _buildInputBar(showDivider: !showSuggestions),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return SafeArea(
      bottom: false,
      child: Container(
        decoration: const BoxDecoration(
          border: Border(
            bottom: BorderSide(color: StitchTokens.outlineVariant),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
        child: Row(
          children: [
            SizedBox(
              width: 40,
              height: 40,
              child: Material(
                color: StitchTokens.surfaceContainer,
                borderRadius: StitchTokens.borderMd,
                child: IconButton(
                  tooltip: appLabel(context, AppText.back),
                  onPressed: () => Navigator.of(context).maybePop(),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 40,
                    height: 40,
                  ),
                  icon: const Icon(
                    Icons.arrow_back_rounded,
                    size: 20,
                    color: StitchTokens.onSurfaceVariant,
                  ),
                ),
              ),
            ),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.auto_awesome_rounded,
                        size: 18,
                        color: StitchTokens.emberOrange,
                      ),
                      const SizedBox(width: 4),
                      LocalizedText(AppText.uiGuru061d8a,
                        style: StitchTokens.headlineMd.copyWith(
                          color: StitchTokens.onSurface,
                        ),
                      ),
                    ],
                  ),
                  LocalizedText(AppText.nutritionAssistant,
                    style: StitchTokens.labelSm.copyWith(
                      color: StitchTokens.secondary,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: const BoxDecoration(
                color: StitchTokens.surfaceContainerHigh,
                borderRadius: BorderRadius.all(
                  Radius.circular(StitchTokens.radiusFull),
                ),
              ),
              child: LocalizedText(AppText.uiPRO7821a0,
                style: StitchTokens.labelSm.copyWith(
                  color: StitchTokens.success,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDailyPill() {
    final profile = DietPlanService.instance.profile;
    final calories = MealStore.instance.todayCalories;
    final protein = MealStore.instance.todayProtein.round();
    final target = profile?.targetCalories;
    final summary = target == null
        ? 'Today: $calories kcal · ${protein}g P'
        : 'Today: $calories / $target kcal · ${protein}g P';

    return Padding(
      padding: const EdgeInsets.only(bottom: StitchTokens.gutterMd),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: const BoxDecoration(
            color: StitchTokens.surfaceContainerLow,
            borderRadius: BorderRadius.all(
              Radius.circular(StitchTokens.radiusFull),
            ),
          ),
          child: Text(
            summary,
            textAlign: TextAlign.center,
            style: StitchTokens.monoSm.copyWith(
              color: StitchTokens.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }

  /// Shown in place of the composer once the backend has refused with
  /// 403 `pro_required`: Guru needs Pro, so point at the plans instead of
  /// letting the user type into a box that can never answer.
  Widget _buildUpsellBar() {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        decoration: BoxDecoration(
          color: StitchTokens.surfaceContainerLowest,
          border: Border(top: BorderSide(color: StitchTokens.outlineVariant)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.lock_outline_rounded,
                  size: 18,
                  color: StitchTokens.emberOrange,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: LocalizedText(AppText.uiGuruIsAProFeatureUpgradeToKeepChatting,
                    style: StitchTokens.bodyMd.copyWith(
                      color: StitchTokens.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SubscriptionScreen()),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: StitchTokens.primaryContainer,
                  foregroundColor: StitchTokens.onPrimaryContainer,
                  shape: const StadiumBorder(),
                  textStyle: StitchTokens.labelLg,
                ),
                child: const LocalizedText(AppText.seePlans),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Empty-state guidance: with only the greeting in the thread, offer a few
  /// tappable openers instead of leaving the user staring at a blank composer.
  Widget _buildSuggestions() {
    const prompts = ['High-protein dinner', '100g paneer macros'];
    return Container(
      decoration: const BoxDecoration(
        color: StitchTokens.surfaceContainerLowest,
        border: Border(top: BorderSide(color: StitchTokens.outlineVariant)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 11, 16, 4),
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final p in prompts)
              Material(
                color: StitchTokens.surfaceContainerLow,
                borderRadius: const BorderRadius.all(
                  Radius.circular(StitchTokens.radiusFull),
                ),
                child: InkWell(
                  onTap: () => _send(p),
                  borderRadius: const BorderRadius.all(
                    Radius.circular(StitchTokens.radiusFull),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    child: Text(
                      p,
                      style: StitchTokens.labelSm.copyWith(
                        color: StitchTokens.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildInputBar({required bool showDivider}) {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 0, 16, 9),
        decoration: BoxDecoration(
          color: StitchTokens.surface,
          border: showDivider
              ? const Border(
                  top: BorderSide(color: StitchTokens.outlineVariant),
                )
              : null,
        ),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _input,
                enabled: !_busy,
                textInputAction: TextInputAction.send,
                onSubmitted: _send,
                maxLength: 2000,
                buildCounter:
                    (
                      _, {
                      required currentLength,
                      required isFocused,
                      maxLength,
                    }) => null,
                decoration: InputDecoration(
                  counterText: '',
                  hintText: appLabel(context, AppText.uiLabel925a8f6f8a36),
                  hintStyle: StitchTokens.bodyMd.copyWith(
                    color: StitchTokens.onSurfaceVariant,
                  ),
                  isDense: true,
                  filled: true,
                  fillColor: StitchTokens.surfaceContainerLow,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide.none,
                  ),
                ),
                style: StitchTokens.bodyMd.copyWith(
                  color: StitchTokens.onSurface,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Container(
              decoration: const BoxDecoration(
                color: StitchTokens.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: IconButton(
                tooltip: appLabel(context, AppText.uiLabel93a26b1eaff9),
                onPressed: _busy || !_restored
                    ? null
                    : () => _send(_input.text),
                icon: const Icon(
                  Icons.arrow_upward_rounded,
                  color: StitchTokens.onPrimaryContainer,
                  size: 20,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChatBubble extends StatelessWidget {
  final _ChatMessage message;
  const _ChatBubble({required this.message});

  @override
  Widget build(BuildContext context) {
    final isUser = message.role == _Role.user;
    final maxBubbleWidth =
        MediaQuery.sizeOf(context).width * (isUser ? 0.8 : 0.7);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        mainAxisAlignment: isUser
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        children: [
          if (!isUser)
            Container(
              margin: const EdgeInsets.only(right: StitchTokens.gutterSm),
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: StitchTokens.surfaceContainerHigh,
                borderRadius: StitchTokens.borderMd,
              ),
              child: const Icon(
                Icons.auto_awesome_rounded,
                color: StitchTokens.emberOrange,
                size: 16,
              ),
            ),
          Flexible(
            child: Align(
              alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxBubbleWidth),
                child: Container(
                  padding: const EdgeInsets.all(StitchTokens.gutterLg),
                  decoration: BoxDecoration(
                    color: isUser
                        ? StitchTokens.primaryContainer
                        : StitchTokens.surfaceContainer,
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(16),
                      topRight: const Radius.circular(16),
                      bottomLeft: Radius.circular(isUser ? 16 : 4),
                      bottomRight: Radius.circular(isUser ? 4 : 16),
                    ),
                  ),
                  child: Text(
                    message.text,
                    style: StitchTokens.bodyMd.copyWith(
                      color: isUser
                          ? StitchTokens.onPrimaryContainer
                          : StitchTokens.onSurface,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TypingBubble extends StatelessWidget {
  const _TypingBubble();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Container(
            margin: const EdgeInsets.only(right: StitchTokens.gutterSm),
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: StitchTokens.surfaceContainerHigh,
              borderRadius: StitchTokens.borderMd,
            ),
            child: const Icon(
              Icons.auto_awesome_rounded,
              color: StitchTokens.emberOrange,
              size: 16,
            ),
          ),
          Container(
            padding: const EdgeInsets.all(StitchTokens.gutterLg),
            decoration: BoxDecoration(
              color: StitchTokens.surfaceContainer,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const SizedBox(
              width: 34,
              height: 10,
              child: LinearProgressIndicator(
                backgroundColor: Colors.transparent,
                color: StitchTokens.emberOrange,
                minHeight: 3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
