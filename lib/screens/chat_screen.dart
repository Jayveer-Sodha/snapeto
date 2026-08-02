import 'package:flutter/material.dart';
import 'package:gpt_markdown/gpt_markdown.dart';
import '../main.dart';
import '../services/chat_service.dart';
import '../theme/app_theme.dart';
import '../utils/responsive.dart';
import 'chat_history_screen.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  List<ChatTurn> _turns = [];
  bool _busy = false;
  bool _loading = true;
  bool _modelReady = false;
  String? _warmError;

  static const _suggestions = [
    'How much protein today?',
    'What did I eat too much of this week?',
    'Suggest a light Indian dinner',
    'Is dal makhani okay if I\'m cutting?',
  ];

  @override
  void initState() {
    super.initState();
    _load();
    _warm();
  }

  Future<void> _load() async {
    final turns = await services.chat.loadHistory();
    if (!mounted) return;
    setState(() {
      _turns = turns;
      _loading = false;
    });
    _scrollToBottom();
  }

  /// Warm the on-device model. Runs once per app launch.
  /// If the user navigates away mid-warm, the future continues and finishes
  /// in the background — subsequent visits see _modelReady = true instantly.
  Future<void> _warm() async {
    if (services.gemma.isReady) {
      setState(() => _modelReady = true);
      return;
    }
    try {
      await services.gemma.warmUp();
      if (!mounted) return;
      setState(() => _modelReady = true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _warmError = '$e');
    }
  }

  Future<void> _send([String? presetText]) async {
    final text = (presetText ?? _input.text).trim();
    if (text.isEmpty || _busy) return;
    _input.clear();
    final now = DateTime.now();
    setState(() {
      _busy = true;
      _turns = [
        ..._turns,
        ChatTurn(role: 'user', content: text, sentAt: now),
      ];
    });
    _scrollToBottom();

    try {
      var firstTokenReceived = false;
      final buffer = StringBuffer();
      final assistantStartedAt = DateTime.now();
      await for (final token in services.chat.stream(text)) {
        if (!mounted) return;
        buffer.write(token);
        setState(() {
          if (!firstTokenReceived) {
            firstTokenReceived = true;
            _turns = [
              ..._turns,
              ChatTurn(
                role: 'assistant',
                content: buffer.toString(),
                sentAt: assistantStartedAt,
              ),
            ];
          } else {
            final last = _turns.last;
            _turns = [
              ..._turns.sublist(0, _turns.length - 1),
              ChatTurn(
                role: last.role,
                content: buffer.toString(),
                sentAt: last.sentAt,
              ),
            ];
          }
        });
        _snapToBottomIfClose();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _turns = [
          ..._turns,
          ChatTurn(
            role: 'assistant',
            content: 'Sorry — something went wrong. ($e)',
            sentAt: DateTime.now(),
          ),
        ];
      });
    }

    if (!mounted) return;
    setState(() => _busy = false);
    _scrollToBottom();
  }

  Future<void> _newChat() async {
    await services.chat.newChat();
    if (!mounted) return;
    setState(() {
      _turns = [];
    });
  }

  Future<void> _openHistory() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const ChatHistoryScreen()),
    );
    if (!mounted) return;
    // Reload the (possibly-switched) active chat's messages.
    setState(() => _loading = true);
    await _load();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOut,
        );
      }
    });
  }

  /// During token streaming we want a calm follow — short eased animation,
  /// and only if the user is already near the bottom (so they can scroll up
  /// to re-read older messages without being yanked back).
  void _snapToBottomIfClose() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      final pos = _scroll.position;
      final distance = pos.maxScrollExtent - pos.pixels;
      if (distance < 200) {
        _scroll.animateTo(
          pos.maxScrollExtent,
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _Header(onNew: _newChat, onHistory: _openHistory),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : !_modelReady
                      ? _ModelLoadingState(error: _warmError)
                      : _turns.isEmpty
                      ? _EmptyState(onTap: _send)
                      : PageContainer(
                          padding: EdgeInsets.zero,
                          child: ListView.builder(
                            controller: _scroll,
                            padding:
                                const EdgeInsets.fromLTRB(20, 8, 20, 8),
                            itemCount: _turns.length +
                                (_busy &&
                                        (_turns.isEmpty ||
                                            _turns.last.role == 'user')
                                    ? 1
                                    : 0),
                            itemBuilder: (_, i) {
                              if (i == _turns.length) {
                                return const _ThinkingBubble(
                                    key: ValueKey('thinking'));
                              }
                              final turn = _turns[i];
                              return _Bubble(
                                key: ValueKey(
                                    '${turn.role}-${turn.sentAt.millisecondsSinceEpoch}'),
                                turn: turn,
                              );
                            },
                          ),
                        ),
            ),
            if (!_loading && _modelReady && _turns.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final s in _suggestions)
                      _Chip(label: s, onTap: () => _send(s)),
                  ],
                ),
              ),
            _InputBar(
              controller: _input,
              busy: _busy,
              enabled: _modelReady,
              onSend: () => _send(),
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final VoidCallback onNew;
  final VoidCallback onHistory;
  const _Header({required this.onNew, required this.onHistory});
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 14, 16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border(bottom: BorderSide(color: AppTheme.line)),
      ),
      child: Row(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppTheme.green, AppTheme.greenAccent],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.green.withValues(alpha: 0.22),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Center(
                  child: Icon(Icons.eco_rounded,
                      color: Colors.white, size: 22),
                ),
              ),
              // online dot
              Positioned(
                right: -1,
                bottom: -1,
                child: Container(
                  width: 13,
                  height: 13,
                  decoration: BoxDecoration(
                    color: AppTheme.green,
                    shape: BoxShape.circle,
                    border: Border.all(
                        color: Theme.of(context).colorScheme.surface,
                        width: 2),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('Dr. Snapeto',
                        style: t.titleLarge?.copyWith(
                          fontSize: 17,
                          letterSpacing: -0.3,
                        )),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppTheme.greenSoft,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'CDE',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.greenDeep,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  'Your personal nutritionist',
                  style: t.bodyMedium?.copyWith(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Conversations',
            icon: const Icon(Icons.history_rounded, size: 20),
            onPressed: onHistory,
          ),
          IconButton(
            tooltip: 'New conversation',
            icon: const Icon(Icons.add_comment_outlined, size: 20),
            onPressed: onNew,
          ),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  final ChatTurn turn;
  const _Bubble({super.key, required this.turn});
  @override
  Widget build(BuildContext context) {
    final isUser = turn.role == 'user';
    final maxBubbleWidth = MediaQuery.sizeOf(context).width * 0.82;
    final textStyle = TextStyle(
      fontFamily: 'Inter',
      fontSize: 14,
      height: 1.55,
      letterSpacing: -0.1,
      color: isUser ? Colors.white : AppTheme.ink,
    );
    final bubble = Container(
      // Assistant bubble takes its full allowed width immediately so it
      // doesn't grow sideways during streaming — only height changes as
      // new lines appear. User bubble hugs short content.
      width: isUser ? null : maxBubbleWidth,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isUser ? AppTheme.green : AppTheme.surface2,
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(18),
          topRight: const Radius.circular(18),
          bottomLeft: Radius.circular(isUser ? 18 : 6),
          bottomRight: Radius.circular(isUser ? 6 : 18),
        ),
      ),
      child: isUser
          ? Text(turn.content, style: textStyle)
          : GptMarkdown(
              turn.content,
              style: textStyle,
            ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment:
            isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        children: [
          if (isUser)
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxBubbleWidth),
              child: bubble,
            )
          else
            bubble,
        ],
      ),
    );
  }
}

class _ThinkingBubble extends StatefulWidget {
  const _ThinkingBubble({super.key});
  @override
  State<_ThinkingBubble> createState() => _ThinkingBubbleState();
}

class _ThinkingBubbleState extends State<_ThinkingBubble>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1200))
      ..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: AppTheme.surface2,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(18),
              topRight: Radius.circular(18),
              bottomLeft: Radius.circular(6),
              bottomRight: Radius.circular(18),
            ),
          ),
          child: AnimatedBuilder(
            animation: _ctrl,
            builder: (_, _) {
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(3, (i) {
                  final phase = (_ctrl.value - i * 0.18).clamp(0.0, 1.0);
                  final pulse = (1.0 - (phase * 2 - 1).abs()).clamp(0.3, 1.0);
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppTheme.muted.withValues(alpha: pulse),
                      ),
                    ),
                  );
                }),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _Chip({required this.label, required this.onTap});
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          border: Border.all(color: AppTheme.line),
          borderRadius: BorderRadius.circular(99),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
            color: AppTheme.ink2,
          ),
        ),
      ),
    );
  }
}

class _InputBar extends StatelessWidget {
  final TextEditingController controller;
  final bool busy;
  final bool enabled;
  final VoidCallback onSend;
  const _InputBar({
    required this.controller,
    required this.busy,
    required this.enabled,
    required this.onSend,
  });

  @override
  Widget build(BuildContext context) {
    final inactive = busy || !enabled;
    return Container(
      // Transparent wrapper — lets the page canvas show through so the input
      // doesn't stack as a second white bar above the nav.
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              enabled: !inactive,
              minLines: 1,
              maxLines: 4,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => onSend(),
              decoration: InputDecoration(
                hintText: !enabled
                    ? 'Loading model…'
                    : busy
                        ? 'Thinking…'
                        : 'Ask about your meals…',
                fillColor: Theme.of(context).colorScheme.surface,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: inactive ? null : onSend,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: inactive ? AppTheme.muted : AppTheme.green,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.send_rounded,
                  color: Colors.white, size: 18),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModelLoadingState extends StatelessWidget {
  final String? error;
  const _ModelLoadingState({this.error});
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: AppTheme.greenSoft,
                borderRadius: BorderRadius.circular(22),
              ),
              child: const Icon(Icons.memory_rounded,
                  color: AppTheme.greenDeep, size: 32),
            ),
            const SizedBox(height: 18),
            if (error != null) ...[
              Text('Couldn\'t load Gemma',
                  style: t.titleLarge?.copyWith(fontSize: 17)),
              const SizedBox(height: 6),
              Text(error!,
                  textAlign: TextAlign.center,
                  style: t.bodyMedium?.copyWith(color: AppTheme.danger)),
            ] else ...[
              Text('Waking up Gemma',
                  style: t.titleLarge?.copyWith(fontSize: 17)),
              const SizedBox(height: 6),
              Text(
                'First time today — loading the 2.4 GB on-device model into memory. About 10–15 seconds. After this, replies are instant.',
                textAlign: TextAlign.center,
                style: t.bodyMedium,
              ),
              const SizedBox(height: 24),
              const SizedBox(
                width: 120,
                child: LinearProgressIndicator(minHeight: 4),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final ValueChanged<String> onTap;
  const _EmptyState({required this.onTap});
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.surface2,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(18),
                topRight: Radius.circular(18),
                bottomLeft: Radius.circular(6),
                bottomRight: Radius.circular(18),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Namaste 🙏',
                  style: t.bodyLarge?.copyWith(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.greenDeep,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'I can see your meals, profile and 30-day trends. Ask me anything about your eating — protein gaps, weekend trends, what to swap for dinner, whether your dal is heavy. I won\'t lecture, just help.',
                  style: t.bodyLarge?.copyWith(
                    fontSize: 14,
                    height: 1.55,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'TRY ASKING',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.4,
              color: AppTheme.muted,
            ),
          ),
        ],
      ),
    );
  }
}
