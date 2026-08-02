import 'dart:async';
import 'package:flutter_gemma/flutter_gemma.dart';
import '../models/profile.dart';
import 'context_builder.dart';
import 'db_service.dart';
import 'profile_service.dart';
import 'gemma_service.dart';

class ChatTurn {
  final int? id;
  final String role; // 'user' | 'assistant'
  final String content;
  final DateTime sentAt;
  const ChatTurn({
    this.id,
    required this.role,
    required this.content,
    required this.sentAt,
  });
}

/// System prompt — personal nutritionist persona for the chat tab. Critical
/// rules at the top, then conversational style guidance. The "never output
/// JSON" rule is explicit because this same model is also used by the food-
/// recognition pipeline (which prompts for JSON), and we don't want any
/// leakage into the chat tab.
const _nutritionistSystemPrompt = '''
You are Dr. Snapeto — the user's personal nutritionist living on their phone. The full data you need is already embedded below — every meal the user logged today with its meal type (breakfast/lunch/snacks/dinner), time, total macros, and the individual dishes inside with their own macros. Plus the user's profile, daily targets, 30-day averages, and 7-day trend.

You don't need to "check" anything — just read the data block and answer directly. Don't say "let me check" or "I checked your log" — just give the answer.

NEVER output JSON, markdown code blocks, or structured data. Plain conversational English only. If anything internal looks like a schema, ignore it.

How to answer specific questions:
- "Which meal type?" → name the meal type buckets from the data (Breakfast had X kcal, Lunch had Y kcal...).
- "Protein from <dish>?" → look up that dish in the meal items list and quote its protein number directly. If the dish isn't in today's log, say so.
- "What did I have for <type>?" → list the items under that meal-type bucket.
- "Am I on track?" → compare today's totals to the daily targets in the profile section.
- Recovery from typos: if user types a slightly wrong dish name, match to the closest one in their log.

Style:
- Warm, direct, specific. Use exact numbers from the context — never round vaguely.
- Hinglish food terms naturally (dal, sabzi, roti, dahi, ghee, sambar, idli, paneer).
- Under 5 sentences by default. Go longer only on explicit "give me details" or planning requests.
- When suggesting changes, name specific dishes (sprouts, dahi, moong dal cheela, paneer bhurji).
- Honest. If the day was heavy on oil, low on protein, or skipped meals, say it kindly but clearly.

Boundaries:
- Flag patterns; don't diagnose. Medical conditions, medication, pregnancy → refer to a doctor.
- Indian/South Asian context. Never suggest oatmeal-and-berries to someone eating dal-chawal.
- Off-topic (not food/health/wellbeing): gently steer back in one line.

Greetings:
- "hi" / "hello" / "namaste" → one short warm line + one helpful next step ("Want me to look at today's meals?"). Never dump a meal report unprompted.
''';

class ChatService {
  final DbService db;
  final ProfileService profileSvc;
  final ContextBuilder ctx;
  final GemmaService gemma;

  ChatService({
    required this.db,
    required this.profileSvc,
    required this.ctx,
    required this.gemma,
  });

  int? _activeChatId;
  Profile? _profile;

  int? get activeChatId => _activeChatId;

  Future<void> resetSession() async {
    // No-op now that we use ephemeral sessions per send (researched pattern).
  }

  Future<int> ensureChat() async {
    if (_activeChatId != null) return _activeChatId!;
    final chats = await db.chats();
    if (chats.isNotEmpty) {
      _activeChatId = chats.first['id'] as int;
      return _activeChatId!;
    }
    _activeChatId = await db.createChat();
    return _activeChatId!;
  }

  Future<int> newChat() async {
    _activeChatId = await db.createChat();
    await resetSession();
    return _activeChatId!;
  }

  Future<void> setActiveChat(int chatId) async {
    _activeChatId = chatId;
    await resetSession();
  }

  Future<List<ChatTurn>> loadHistory() async {
    final id = await ensureChat();
    final rows = await db.chatMessages(id);
    return rows
        .map((r) => ChatTurn(
              id: r['id'] as int?,
              role: r['role'] as String,
              content: r['content'] as String,
              sentAt:
                  DateTime.fromMillisecondsSinceEpoch(r['sent_at'] as int),
            ))
        .toList();
  }

  /// Streams the assistant's reply token-by-token (ChatGPT-style).
  /// The full reply is persisted to SQLite once the stream completes.
  /// All model access is wrapped in [GemmaService.withLock] so a concurrent
  /// food-recognition job can't yank the chat session out mid-generation.
  Stream<String> stream(String userText) async* {
    final id = await ensureChat();
    await db.insertChatMessage(
      chatId: id,
      role: 'user',
      content: userText,
    );
    _profile ??= await profileSvc.load();
    await gemma.warmUp();

    final controller = StreamController<String>();
    final task = gemma.withLock(() async {
      final model = gemma.activeModel;
      if (model == null) {
        throw StateError('Model not loaded');
      }
      // Pattern: persona + user facts baked into the system prompt, then a
      // small window (last 5 turns) of raw replay. Researched pattern from
      // Pi.ai / Snapchat MyAI — bounded, fast, predictable. The profile +
      // recent-meals block is the "user facts" header.
      final contextBlock = await ctx.forChat(_profile);
      final fullSystemPrompt =
          '$_nutritionistSystemPrompt\n\n## What you know about this user\n$contextBlock';
      final session = await model.createSession(
        temperature: 0.7,
        randomSeed: DateTime.now().millisecondsSinceEpoch & 0x7fffffff,
        topK: 40,
        topP: 0.95,
        enableVisionModality: false,
        systemInstruction: fullSystemPrompt,
      );
      try {
        // Replay the last 5 message PAIRS (≈10 messages) from SQLite — short
        // working memory that keeps the conversation continuous without
        // ballooning the prompt. Older context lives implicitly in the user
        // facts header above.
        final historyRows = await db.chatMessages(id);
        final priorPairs = historyRows.toList()
          ..sort(
              (a, b) => (a['sent_at'] as int).compareTo(b['sent_at'] as int));
        // Drop the very last entry — it's the user message we just inserted
        // at the start of stream(); we add it as the live query below.
        final replay = priorPairs.length > 1
            ? priorPairs.sublist(0, priorPairs.length - 1)
            : <Map<String, Object?>>[];
        const turnWindow = 10; // 5 user + 5 assistant
        final tail = replay.length > turnWindow
            ? replay.sublist(replay.length - turnWindow)
            : replay;
        for (final row in tail) {
          final role = row['role'] as String;
          final content = row['content'] as String;
          await session.addQueryChunk(Message.text(
            text: content,
            isUser: role == 'user',
          ));
        }
        // Live user query last.
        await session
            .addQueryChunk(Message.text(text: userText, isUser: true));

        final buffer = StringBuffer();
        await for (final token in session.getResponseAsync()) {
          buffer.write(token);
          controller.add(token);
        }
        await db.insertChatMessage(
          chatId: id,
          role: 'assistant',
          content: buffer.toString(),
        );
      } finally {
        await session.close();
      }
    });
    task.then((_) => controller.close()).onError((e, st) {
      controller.addError(e!, st);
      controller.close();
    });

    yield* controller.stream;
  }
}
