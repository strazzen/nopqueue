import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../data/messaging.dart';
import '../../l10n/app_localizations.dart';
import '../../state.dart';
import '../../widgets/common.dart';

/// One conversation: messages (refreshed every few seconds while open) and the composer, or a notice
/// when writing is no longer allowed.
class ChatPage extends ConsumerStatefulWidget {
  const ChatPage({super.key, required this.conversationId});

  final String conversationId;

  @override
  ConsumerState<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends ConsumerState<ChatPage> {
  static const _refreshEvery = Duration(seconds: 5);

  final _text = TextEditingController();
  List<ChatMessage> _messages = const [];
  Object? _error;
  bool _loading = true;
  bool _sending = false;
  Timer? _timer;

  MessagingApi get _api => ref.read(messagingApiProvider);

  @override
  void initState() {
    super.initState();
    _load(markRead: true);
    _timer = Timer.periodic(_refreshEvery, (_) => _load());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _text.dispose();
    super.dispose();
  }

  Future<void> _load({bool markRead = false}) async {
    try {
      final messages = await _api.getMessages(widget.conversationId);
      final changed = messages.isNotEmpty && (_messages.isEmpty || messages.first.id != _messages.first.id);
      if (!mounted) return;
      setState(() {
        _messages = messages;
        _error = null;
        _loading = false;
      });
      if (markRead || changed) {
        await _api.markRead(widget.conversationId);
        ref.invalidate(unreadCountsProvider);
        ref.invalidate(conversationsProvider);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e;
          _loading = false;
        });
      }
    }
  }

  Future<void> _send() async {
    final body = _text.text.trim();
    if (body.isEmpty) return;
    setState(() => _sending = true);
    try {
      await _api.send(widget.conversationId, body);
      _text.clear();
      await _load();
    } catch (e) {
      if (mounted) showMessage(context, errorMessage(context, e, conflict: AppLocalizations.of(context).chatClosed), error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final summary = ref.watch(conversationsProvider).value?.where((c) => c.id == widget.conversationId).firstOrNull;
    final canWrite = summary?.canWrite ?? true;

    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(summary?.title ?? l10n.tabMessages),
          if (summary?.subtitle != null) Text(summary!.subtitle!, style: Theme.of(context).textTheme.bodySmall),
        ]),
      ),
      body: Column(children: [
        Expanded(
          child: _loading
              ? const LoadingView()
              : _error != null && _messages.isEmpty
                  ? ErrorView(error: _error!, onRetry: () => _load(markRead: true))
                  : _messages.isEmpty
                      ? Center(child: Text(l10n.noMessagesYet))
                      : ListView.builder(
                          reverse: true,
                          padding: const EdgeInsets.all(12),
                          itemCount: _messages.length,
                          itemBuilder: (context, i) => _Bubble(message: _messages[i], showSender: summary?.kind != ConversationKind.direct),
                        ),
        ),
        SafeArea(
          top: false,
          child: canWrite
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 8, 8),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Expanded(
                      child: TextField(
                        controller: _text,
                        minLines: 1,
                        maxLines: 5,
                        maxLength: 2000,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: InputDecoration(hintText: l10n.writeMessage, counterText: ''),
                      ),
                    ),
                    IconButton.filled(
                      tooltip: l10n.send,
                      onPressed: _sending ? null : _send,
                      icon: const Icon(Icons.send),
                    ),
                  ]),
                )
              : ListTile(leading: const Icon(Icons.lock_outline), title: Text(l10n.chatClosed)),
        ),
      ]),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message, required this.showSender});

  final ChatMessage message;
  final bool showSender;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final mine = message.isMine;
    final time = DateFormat.Hm(Localizations.localeOf(context).toLanguageTag()).format(message.sentAt.toLocal());
    final who = message.fromClub && message.operatorName != null
        ? '${message.senderName} · ${message.operatorName}'
        : message.senderName;

    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.78),
        margin: const EdgeInsets.symmetric(vertical: 3),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: mine ? scheme.primary : scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (!mine && (showSender || message.fromClub))
            Text(who, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: scheme.primary)),
          Text(message.body, style: TextStyle(color: mine ? scheme.onPrimary : null)),
          const SizedBox(height: 2),
          Text(time, style: TextStyle(fontSize: 11, color: mine ? scheme.onPrimary.withValues(alpha: 0.8) : scheme.onSurfaceVariant)),
        ]),
      ),
    );
  }
}

/// Opens (creating it on first use) a conversation and pushes the chat page.
Future<void> openConversation(BuildContext context, WidgetRef ref, Future<String> Function(MessagingApi api) start) async {
  try {
    final id = await start(ref.read(messagingApiProvider));
    ref.invalidate(conversationsProvider);
    if (context.mounted) {
      await Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(builder: (_) => ChatPage(conversationId: id)),
      );
    }
  } catch (e) {
    if (context.mounted) showMessage(context, errorMessage(context, e), error: true);
  }
}
