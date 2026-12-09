import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/assets.dart';
import '../../data/messaging.dart';
import '../../l10n/app_localizations.dart';
import '../../state.dart';
import '../../widgets/common.dart';

/// Messages tab: my conversations (players, matches, clubs) and my clubs' announcements.
class MessagesPage extends ConsumerStatefulWidget {
  const MessagesPage({super.key});

  @override
  ConsumerState<MessagesPage> createState() => _MessagesPageState();
}

class _MessagesPageState extends ConsumerState<MessagesPage> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final unread = ref.watch(unreadCountsProvider).value ?? UnreadCounts.none;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.tabMessages)),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: SegmentedButton<int>(
            segments: [
              ButtonSegment(value: 0, label: Text(l10n.conversations), icon: _count(unread.conversations)),
              ButtonSegment(value: 1, label: Text(l10n.announcements), icon: _count(unread.announcements)),
            ],
            selected: {_tab},
            showSelectedIcon: false,
            onSelectionChanged: (v) {
              setState(() => _tab = v.first);
              if (v.first == 1) _markAnnouncementsRead();
            },
          ),
        ),
        Expanded(child: _tab == 0 ? const _Conversations() : const _Announcements()),
      ]),
    );
  }

  Widget? _count(int n) => n == 0 ? null : Badge(label: Text('$n'));

  Future<void> _markAnnouncementsRead() async {
    try {
      await ref.read(messagingApiProvider).markAnnouncementsRead();
      ref.invalidate(unreadCountsProvider);
    } catch (_) {
      // Not worth an error: the badge just stays until the next refresh.
    }
  }
}

String _when(BuildContext context, DateTime? utc) {
  if (utc == null) return '';
  final local = utc.toLocal();
  final now = DateTime.now();
  final locale = Localizations.localeOf(context).toLanguageTag();
  final sameDay = local.year == now.year && local.month == now.month && local.day == now.day;
  return sameDay ? DateFormat.Hm(locale).format(local) : DateFormat.MMMd(locale).format(local);
}

class _Conversations extends ConsumerWidget {
  const _Conversations();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final list = ref.watch(conversationsProvider);
    return list.when(
      loading: () => const LoadingView(),
      error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(conversationsProvider)),
      data: (items) => items.isEmpty
          ? EmptyView(icon: Icons.forum_outlined, title: l10n.noConversations, body: l10n.noConversationsBody)
          : RefreshIndicator(
              onRefresh: () => ref.refresh(conversationsProvider.future),
              child: ListView.separated(
                itemCount: items.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, i) {
                  final c = items[i];
                  final icon = switch (c.kind) {
                    ConversationKind.match => Icons.sports_tennis,
                    ConversationKind.club => Icons.storefront_outlined,
                    ConversationKind.direct => null,
                  };
                  return ListTile(
                    leading: icon == null
                        ? PlayerAvatar(name: c.title, photoUrl: c.photoUrl)
                        : CircleAvatar(child: Icon(icon)),
                    title: Text(c.title, style: c.unreadCount > 0 ? const TextStyle(fontWeight: FontWeight.w700) : null),
                    subtitle: Text(
                      c.lastMessagePreview ?? c.subtitle ?? l10n.noMessagesYet,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(_when(context, c.lastMessageAt), style: Theme.of(context).textTheme.bodySmall),
                        const SizedBox(height: 4),
                        if (c.unreadCount > 0) Badge(label: Text('${c.unreadCount}')),
                        if (!c.canWrite) const Icon(Icons.lock_outline, size: 16),
                      ],
                    ),
                    onTap: () => context.push('/chat/${c.id}'),
                  );
                },
              ),
            ),
    );
  }
}

class _Announcements extends ConsumerWidget {
  const _Announcements();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final list = ref.watch(announcementsProvider);
    final text = Theme.of(context).textTheme;
    return list.when(
      loading: () => const LoadingView(),
      error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(announcementsProvider)),
      data: (items) => items.isEmpty
          ? EmptyView(icon: Icons.campaign_outlined, title: l10n.noAnnouncements, body: l10n.noAnnouncementsBody)
          : RefreshIndicator(
              onRefresh: () => ref.refresh(announcementsProvider.future),
              child: ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, i) {
                  final a = items[i];
                  final cover = assetUrl(a.coverImageUrl);
                  return Card(
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => context.push('/announcement/${a.id}'),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        if (cover != null)
                          AspectRatio(
                            aspectRatio: 16 / 9,
                            child: Image.network(cover, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox.shrink()),
                          ),
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Row(children: [
                              Icon(Icons.campaign, size: 18, color: Theme.of(context).colorScheme.primary),
                              const SizedBox(width: 6),
                              Expanded(child: Text(a.clubName, style: text.labelLarge)),
                              if (!a.isRead) Badge(label: Text(l10n.newBadge)),
                            ]),
                            const SizedBox(height: 8),
                            Text(a.title, style: text.titleMedium),
                            const SizedBox(height: 4),
                            Text(a.body, maxLines: 4, overflow: TextOverflow.ellipsis),
                            const SizedBox(height: 8),
                            Row(children: [
                              Expanded(
                                child: Text(
                                  [
                                    formatDate(context, a.publishedAt),
                                    if (a.editedAt != null) l10n.announcementEdited,
                                    if (a.membersOnly) l10n.membersOnly,
                                  ].join(' · '),
                                  style: text.bodySmall,
                                ),
                              ),
                              Text(l10n.readMore,
                                  style: text.labelMedium?.copyWith(color: Theme.of(context).colorScheme.primary)),
                            ]),
                          ]),
                        ),
                      ]),
                    ),
                  );
                },
              ),
            ),
    );
  }
}
