import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../main.dart';
import '../theme/app_theme.dart';
import '../utils/responsive.dart';

class ChatHistoryScreen extends StatefulWidget {
  const ChatHistoryScreen({super.key});
  @override
  State<ChatHistoryScreen> createState() => _ChatHistoryScreenState();
}

class _ChatItem {
  final int id;
  final DateTime createdAt;
  final String? title;
  final String preview;
  final int messageCount;
  const _ChatItem({
    required this.id,
    required this.createdAt,
    this.title,
    required this.preview,
    required this.messageCount,
  });
}

class _ChatHistoryScreenState extends State<ChatHistoryScreen> {
  List<_ChatItem> _chats = [];
  bool _loading = true;
  int? _activeChatId;

  @override
  void initState() {
    super.initState();
    _activeChatId = services.chat.activeChatId;
    _load();
  }

  Future<void> _load() async {
    final rows = await services.db.chats();
    final items = <_ChatItem>[];
    for (final r in rows) {
      final id = r['id'] as int;
      final msgs = await services.db.chatMessages(id);
      final firstUser = msgs.firstWhere(
        (m) => m['role'] == 'user',
        orElse: () => msgs.isNotEmpty ? msgs.first : <String, Object?>{},
      );
      final preview = (firstUser['content'] as String?)?.trim() ?? '(empty)';
      items.add(_ChatItem(
        id: id,
        createdAt:
            DateTime.fromMillisecondsSinceEpoch(r['created_at'] as int),
        title: r['title'] as String?,
        preview: preview,
        messageCount: msgs.length,
      ));
    }
    if (!mounted) return;
    setState(() {
      _chats = items;
      _loading = false;
    });
  }

  Future<void> _open(_ChatItem item) async {
    await services.chat.setActiveChat(item.id);
    if (!mounted) return;
    Navigator.of(context).pop(item.id);
  }

  Future<void> _newChat() async {
    await services.chat.newChat();
    if (!mounted) return;
    Navigator.of(context).pop(services.chat.activeChatId);
  }

  Future<void> _delete(_ChatItem item) async {
    final confirm = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Delete this conversation?',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(item.preview,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium),
              const SizedBox(height: 22),
              FilledButton(
                style:
                    FilledButton.styleFrom(backgroundColor: AppTheme.danger),
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('Delete'),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Cancel'),
              ),
            ],
          ),
        ),
      ),
    );
    if (confirm != true) return;
    await services.db.deleteChat(item.id);
    if (item.id == _activeChatId) {
      await services.chat.resetSession();
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Conversations'),
        leading: const BackButton(),
        actions: [
          IconButton(
            tooltip: 'New conversation',
            icon: const Icon(Icons.add_comment_outlined),
            onPressed: _newChat,
          ),
        ],
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _chats.isEmpty
                ? _Empty(onNew: _newChat)
                : PageContainer(
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(0, 8, 0, 40),
                      itemCount: _chats.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 6),
                      itemBuilder: (_, i) {
                        final item = _chats[i];
                        final active = item.id == _activeChatId;
                        return _ChatRow(
                          item: item,
                          active: active,
                          onTap: () => _open(item),
                          onDelete: () => _delete(item),
                        );
                      },
                    ),
                  ),
      ),
    );
  }
}

class _ChatRow extends StatelessWidget {
  final _ChatItem item;
  final bool active;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  const _ChatRow({
    required this.item,
    required this.active,
    required this.onTap,
    required this.onDelete,
  });
  @override
  Widget build(BuildContext context) {
    final relative = _relativeTime(item.createdAt);
    return Dismissible(
      key: ValueKey(item.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        decoration: BoxDecoration(
          color: AppTheme.danger.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Icon(Icons.delete_outline_rounded,
            color: AppTheme.danger),
      ),
      confirmDismiss: (_) async {
        onDelete();
        return false;
      },
      child: Material(
        color: active ? AppTheme.greenSoft : AppTheme.surface2,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: active ? AppTheme.green : Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.chat_bubble_outline_rounded,
                    size: 18,
                    color: active ? Colors.white : AppTheme.greenDeep,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.preview,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: active ? AppTheme.greenDeep : AppTheme.ink,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$relative · ${item.messageCount} message${item.messageCount == 1 ? "" : "s"}',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 11,
                          color: active
                              ? AppTheme.greenDeep.withValues(alpha: 0.7)
                              : AppTheme.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (active) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppTheme.green,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: const Text(
                      'Active',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _relativeTime(DateTime t) {
    final now = DateTime.now();
    final delta = now.difference(t);
    if (delta.inMinutes < 1) return 'Just now';
    if (delta.inMinutes < 60) return '${delta.inMinutes} min ago';
    if (delta.inHours < 24) return '${delta.inHours} h ago';
    if (delta.inDays < 7) return '${delta.inDays} d ago';
    return DateFormat('d MMM').format(t);
  }
}

class _Empty extends StatelessWidget {
  final VoidCallback onNew;
  const _Empty({required this.onNew});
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
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: AppTheme.greenSoft,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Icon(Icons.chat_bubble_outline_rounded,
                  color: AppTheme.greenDeep, size: 28),
            ),
            const SizedBox(height: 16),
            Text('No conversations yet',
                style: t.titleLarge?.copyWith(fontSize: 16)),
            const SizedBox(height: 6),
            Text('Ask Snapeto anything to start one.',
                style: t.bodyMedium, textAlign: TextAlign.center),
            const SizedBox(height: 22),
            OutlinedButton.icon(
              onPressed: onNew,
              icon: const Icon(Icons.add, size: 16),
              label: const Text('Start a conversation'),
            ),
          ],
        ),
      ),
    );
  }
}
