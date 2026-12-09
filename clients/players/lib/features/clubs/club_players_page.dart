import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/booking_models.dart';
import '../../data/models.dart';
import '../../l10n/app_localizations.dart';
import '../../state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../messages/chat_page.dart';

/// The other players of a club I'm linked to, with their levels: here I give (or change) my opinion.
class ClubPlayersPage extends ConsumerStatefulWidget {
  const ClubPlayersPage({super.key, required this.clubId, required this.clubName});

  final String clubId;
  final String clubName;

  @override
  ConsumerState<ClubPlayersPage> createState() => _ClubPlayersPageState();
}

class _ClubPlayersPageState extends ConsumerState<ClubPlayersPage> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final clubId = widget.clubId;
    final mates = ref.watch(clubMatesProvider(clubId));

    return Scaffold(
      appBar: AppBar(title: Text(l10n.clubPlayersTitle(widget.clubName))),
      body: mates.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(clubMatesProvider(clubId))),
        data: (list) {
          if (list.isEmpty) {
            return RefreshIndicator(
              onRefresh: () => ref.refresh(clubMatesProvider(clubId).future),
              child: LayoutBuilder(
                builder: (context, box) => ListView(children: [
                  SizedBox(
                    height: box.maxHeight,
                    child: EmptyView(icon: Icons.groups_outlined, title: l10n.noClubPlayers, body: l10n.noClubPlayersBody),
                  ),
                ]),
              ),
            );
          }
          final shown = list.where((m) => matesSearchMatches(m, _search.text)).toList();
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText: l10n.searchPlayersHint,
                    suffixIcon: _search.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: l10n.clearSearch,
                            icon: const Icon(Icons.close),
                            onPressed: () => setState(_search.clear),
                          ),
                  ),
                ),
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () => ref.refresh(clubMatesProvider(clubId).future),
                  child: shown.isEmpty
                      ? ListView(children: [
                          Padding(
                            padding: const EdgeInsets.all(32),
                            child: Text(l10n.noPlayersMatch, textAlign: TextAlign.center),
                          ),
                        ])
                      : ListView.separated(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          itemCount: shown.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (context, i) => _MateTile(clubId: clubId, mate: shown[i]),
                        ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// The players search: a number ("3.5" or "3,5") matches the declared level; otherwise every word
/// must appear in first name, last name or nickname, in any order and case.
bool matesSearchMatches(ClubMate mate, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return true;
  final level = double.tryParse(q.replaceAll(',', '.'));
  if (level != null) return mate.selfLevel == level;
  final haystack = '${mate.firstName} ${mate.lastName} ${mate.nickname ?? ''}'.toLowerCase();
  return q.split(RegExp(r'\s+')).every(haystack.contains);
}

class _MateTile extends ConsumerWidget {
  const _MateTile({required this.clubId, required this.mate});

  final String clubId;
  final ClubMate mate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final peer = mate.peerLevel;
    final lines = <String>[
      if (mate.nickname != null) '“${mate.nickname}”',
      '${l10n.mateDeclaredLevel}: ${levelText(l10n, mate.selfLevel)}',
      if (mate.side != PlayingSide.unspecified)
        '${l10n.playingSide}: ${switch (mate.side) {
          PlayingSide.right => l10n.sideRight,
          PlayingSide.left => l10n.sideLeft,
          _ => l10n.sideBoth,
        }}',
      peer.average == null ? l10n.noOpinionsShort : l10n.opinionsShort(peer.average!.toStringAsFixed(1), peer.count),
    ];
    final mine = mate.myRating;

    return ListTile(
      leading: PlayerAvatar(name: mate.fullName, photoUrl: mate.photoUrl),
      title: Text(mate.fullName),
      subtitle: Text(lines.join('\n')),
      isThreeLine: true,
      trailing: mine == null
          ? TextButton(onPressed: () => _rate(context, ref), child: Text(l10n.giveOpinion))
          : ActionChip(
              avatar: const Icon(Icons.edit_outlined, size: 16),
              label: Text(l10n.myOpinion(mine.toStringAsFixed(1))),
              side: const BorderSide(color: NopQueueColors.teal),
              onPressed: () => _rate(context, ref),
            ),
      onTap: () => _actions(context, ref),
    );
  }

  /// Tap on a club mate: write to them or give an opinion.
  Future<void> _actions(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final choice = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(title: Text(mate.fullName, style: Theme.of(context).textTheme.titleMedium)),
          ListTile(leading: const Icon(Icons.chat_bubble_outline), title: Text(l10n.writeTo), onTap: () => Navigator.pop(context, 'write')),
          ListTile(leading: const Icon(Icons.star_outline), title: Text(l10n.giveOpinion), onTap: () => Navigator.pop(context, 'rate')),
        ]),
      ),
    );
    if (!context.mounted) return;
    if (choice == 'write') await openConversation(context, ref, (api) => api.startDirect(mate.playerId));
    if (choice == 'rate' && context.mounted) await _rate(context, ref);
  }

  Future<void> _rate(BuildContext context, WidgetRef ref) async {
    final changed = await showModalBottomSheet<bool>(
      context: context,
      useRootNavigator: true, // above the tab bar, so the sheet rises with the keyboard
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => RatingSheet(mate: mate),
    );
    if (changed == true) ref.invalidate(clubMatesProvider(clubId));
  }
}

/// My opinion of a player: level (required) and an optional comment. The player will see it's from me.
class RatingSheet extends ConsumerStatefulWidget {
  const RatingSheet({super.key, required this.mate});

  final ClubMate mate;

  @override
  ConsumerState<RatingSheet> createState() => _RatingSheetState();
}

class _RatingSheetState extends ConsumerState<RatingSheet> {
  static const maxComment = 500;

  late double? _level = widget.mate.myRating;
  late final _comment = TextEditingController(text: widget.mate.myComment ?? '');
  bool _busy = false;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() => _busy = true);
    try {
      await action();
      if (!mounted) return;
      showMessage(context, done);
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showMessage(context, errorMessage(context, e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final api = ref.read(membersApiProvider);
    final mate = widget.mate;
    final hadOpinion = mate.myRating != null;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.opinionOf(mate.fullName), style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(l10n.opinionSigned, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 16),
          DropdownButtonFormField<double>(
            initialValue: _level,
            decoration: InputDecoration(labelText: l10n.opinionLevel),
            items: [
              for (final level in playingLevels)
                DropdownMenuItem(value: level, child: Text('${level.toStringAsFixed(1)} · ${levelName(l10n, level)}')),
            ],
            onChanged: _busy ? null : (v) => setState(() => _level = v),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _comment,
            enabled: !_busy,
            maxLength: maxComment,
            minLines: 2,
            maxLines: 5,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(labelText: l10n.opinionComment, hintText: l10n.opinionCommentHint),
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: _busy || _level == null
                ? null
                : () => _run(
                      () => api.ratePlayer(mate.playerId, _level!, _comment.text.trim()),
                      l10n.opinionSaved,
                    ),
            child: Text(l10n.save),
          ),
          if (hadOpinion) ...[
            const SizedBox(height: 8),
            TextButton(
              onPressed: _busy ? null : () => _run(() => api.removeMyRating(mate.playerId), l10n.opinionRemoved),
              style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
              child: Text(l10n.removeOpinion),
            ),
          ],
        ],
      ),
    );
  }
}
