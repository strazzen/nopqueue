import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/booking_models.dart';
import '../../l10n/app_localizations.dart';
import '../../theme.dart';

/// The name shown for a seat: the player's or the guest's name.
String seatName(AppLocalizations l10n, Booking booking, int position) {
  final seat = booking.seats.where((s) => s.position == position).firstOrNull;
  return seat?.name ?? (seat?.kind == SeatKind.anonymous ? l10n.guest : '—');
}

/// The score of a played match in its detail: the two pairs with the games of each set, where it stands
/// (waiting for the opponents, contested, confirmed) and what I can do: enter or correct it, confirm or
/// contest it.
class MatchResultCard extends StatelessWidget {
  const MatchResultCard({
    super.key,
    required this.booking,
    required this.myPosition,
    required this.busy,
    required this.onEnter,
    required this.onConfirm,
    required this.onDispute,
  });

  final Booking booking;
  final int? myPosition;
  final bool busy;
  final VoidCallback onEnter;
  final VoidCallback onConfirm;
  final VoidCallback onDispute;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final result = booking.result;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              const Icon(Icons.emoji_events_outlined, size: 20),
              const SizedBox(width: 8),
              Expanded(child: Text(l10n.resultTitle, style: text.titleMedium)),
              if (result != null) _StatusChip(result: result),
            ]),
            const SizedBox(height: 12),
            if (result == null)
              Text(l10n.resultEnterPrompt, style: text.bodyMedium)
            else ...[
              _PairRow(booking: booking, positions: result.teamA, games: [for (final s in result.sets) s.a],
                  won: result.winnerIsA, myPosition: myPosition),
              const SizedBox(height: 6),
              _PairRow(booking: booking, positions: result.teamB, games: [for (final s in result.sets) s.b],
                  won: !result.winnerIsA, myPosition: myPosition),
              const SizedBox(height: 10),
              Text(
                result.submittedByStaff ? l10n.resultEnteredByClub : l10n.resultEnteredBy(result.submittedByName),
                style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
              if (result.status == MatchResultStatus.disputed) ...[
                const SizedBox(height: 4),
                Text(
                  result.disputeNote == null
                      ? l10n.resultDisputedBy(result.disputedByName ?? '—')
                      : '${l10n.resultDisputedBy(result.disputedByName ?? '—')}: “${result.disputeNote}”',
                  style: text.bodySmall?.copyWith(color: scheme.error),
                ),
              ],
            ],
            if (booking.canReviewResult) ...[
              const SizedBox(height: 12),
              Text(result?.submittedByStaff == true ? l10n.resultReviewStaffHint : l10n.resultReviewHint, style: text.bodySmall),
              const SizedBox(height: 8),
              Row(children: [
                // A result entered by the club is only contested: it becomes valid at the deadline.
                if (result?.submittedByStaff != true) ...[
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: busy ? null : onConfirm,
                      icon: const Icon(Icons.check),
                      label: Text(l10n.confirmResult),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: busy ? null : onDispute,
                    icon: const Icon(Icons.report_outlined),
                    label: Text(l10n.disputeResult),
                  ),
                ),
              ]),
            ],
            if (booking.canEnterResult) ...[
              const SizedBox(height: 12),
              (result == null ? FilledButton.icon : OutlinedButton.icon)(
                onPressed: busy ? null : onEnter,
                icon: Icon(result == null ? Icons.edit_note : Icons.edit_outlined),
                label: Text(result == null ? l10n.enterResult : l10n.correctResult),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.result});

  final MatchResult result;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final (label, color) = switch (result.status) {
      MatchResultStatus.pending => (l10n.resultPending, scheme.tertiary),
      MatchResultStatus.disputed => (l10n.resultDisputed, scheme.error),
      MatchResultStatus.confirmed => (l10n.resultConfirmed, NopQueueColors.teal),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(20)),
      child: Text(label, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: color, fontWeight: FontWeight.w600)),
    );
  }
}

class _PairRow extends StatelessWidget {
  const _PairRow({
    required this.booking,
    required this.positions,
    required this.games,
    required this.won,
    required this.myPosition,
  });

  final Booking booking;
  final List<int> positions;
  final List<int> games;
  final bool won;
  final int? myPosition;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final style = Theme.of(context).textTheme.bodyLarge?.copyWith(fontWeight: won ? FontWeight.w700 : null);
    final names = positions
        .map((p) => p == myPosition ? '${seatName(l10n, booking, p)} (${l10n.you})' : seatName(l10n, booking, p))
        .join(' / ');
    return Row(children: [
      Expanded(child: Text(names, style: style)),
      if (won) const Padding(padding: EdgeInsets.only(right: 8), child: Icon(Icons.emoji_events, size: 18, color: NopQueueColors.teal)),
      for (final g in games) SizedBox(width: 28, child: Text('$g', textAlign: TextAlign.center, style: style)),
    ]);
  }
}

/// What the result sheet returns: the pairs (seat positions) and the sets, pair A first.
class ResultInput {
  const ResultInput(this.teamA, this.teamB, this.sets);

  final List<int> teamA;
  final List<int> teamB;
  final List<SetScore> sets;
}

/// Enter or correct the score from my side: my partner, then the games of each set (us – them), 1 to 3 sets.
class ResultSheet extends StatefulWidget {
  const ResultSheet({super.key, required this.booking, required this.myPosition});

  final Booking booking;
  final int myPosition;

  @override
  State<ResultSheet> createState() => _ResultSheetState();
}

class _ResultSheetState extends State<ResultSheet> {
  static const _maxSets = 3;

  late int _partner;
  late final List<(TextEditingController, TextEditingController)> _sets;

  List<int> get _others => [0, 1, 2, 3].where((p) => p != widget.myPosition).toList();

  @override
  void initState() {
    super.initState();
    final existing = widget.booking.result;
    final me = widget.myPosition;
    final myTeam = existing == null ? null : (existing.teamA.contains(me) ? existing.teamA : existing.teamB);
    _partner = myTeam?.firstWhere((p) => p != me, orElse: () => _others.first) ?? _others.first;

    final mineIsA = existing?.teamA.contains(me) ?? true;
    _sets = existing == null
        ? [_newSet(), _newSet()]
        : [
            for (final s in existing.sets)
              (TextEditingController(text: '${mineIsA ? s.a : s.b}'), TextEditingController(text: '${mineIsA ? s.b : s.a}')),
          ];
  }

  (TextEditingController, TextEditingController) _newSet() => (TextEditingController(), TextEditingController());

  @override
  void dispose() {
    for (final (us, them) in _sets) {
      us.dispose();
      them.dispose();
    }
    super.dispose();
  }

  /// The sets filled in (us, them), or null if one is half-filled or not a number.
  List<SetScore>? get _filled {
    final sets = <SetScore>[];
    for (final (us, them) in _sets) {
      if (us.text.isEmpty && them.text.isEmpty) continue;
      final a = int.tryParse(us.text);
      final b = int.tryParse(them.text);
      if (a == null || b == null) return null;
      sets.add(SetScore(a, b));
    }
    return sets;
  }

  bool get _valid {
    final sets = _filled;
    if (sets == null || sets.isEmpty) return false;
    if (sets.any((s) => s.a == s.b)) return false;
    final ours = sets.where((s) => s.a > s.b).length;
    return ours != sets.length - ours;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final me = widget.myPosition;
    final opponents = _others.where((p) => p != _partner).toList();

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(24, 0, 24, 24 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.booking.result == null ? l10n.enterResult : l10n.correctResult, style: text.titleLarge),
            const SizedBox(height: 16),
            Text(l10n.yourPartner, style: text.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final p in _others)
                  ChoiceChip(
                    label: Text(seatName(l10n, widget.booking, p)),
                    selected: _partner == p,
                    onSelected: (_) => setState(() => _partner = p),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              l10n.resultOpponents(opponents.map((p) => seatName(l10n, widget.booking, p)).join(' / ')),
              style: text.bodySmall,
            ),
            const SizedBox(height: 16),
            Row(children: [
              const Expanded(child: SizedBox()),
              SizedBox(width: 64, child: Text(l10n.resultUs, textAlign: TextAlign.center, style: text.labelLarge)),
              const SizedBox(width: 16),
              SizedBox(width: 64, child: Text(l10n.resultThem, textAlign: TextAlign.center, style: text.labelLarge)),
            ]),
            for (var i = 0; i < _sets.length; i++)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(children: [
                  Expanded(child: Text(l10n.resultSet(i + 1), style: text.bodyLarge)),
                  _GamesField(controller: _sets[i].$1, onChanged: () => setState(() {})),
                  const SizedBox(width: 16),
                  _GamesField(controller: _sets[i].$2, onChanged: () => setState(() {})),
                ]),
              ),
            const SizedBox(height: 8),
            Row(children: [
              if (_sets.length < _maxSets)
                TextButton.icon(
                  onPressed: () => setState(() => _sets.add(_newSet())),
                  icon: const Icon(Icons.add),
                  label: Text(l10n.addSet),
                ),
              if (_sets.length > 1)
                TextButton.icon(
                  onPressed: () => setState(() {
                    final (us, them) = _sets.removeLast();
                    us.dispose();
                    them.dispose();
                  }),
                  icon: const Icon(Icons.remove),
                  label: Text(l10n.removeSet),
                ),
            ]),
            if (!_valid && (_filled?.isNotEmpty ?? true))
              Text(l10n.resultInvalid, style: text.bodySmall?.copyWith(color: Theme.of(context).colorScheme.error)),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _valid
                  ? () => Navigator.pop(context, ResultInput([me, _partner], opponents, _filled!))
                  : null,
              child: Text(l10n.saveResult),
            ),
            const SizedBox(height: 8),
            Text(l10n.resultSaveHint, style: text.bodySmall, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

class _GamesField extends StatelessWidget {
  const _GamesField({required this.controller, required this.onChanged});

  final TextEditingController controller;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 64,
        child: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(2)],
          textAlign: TextAlign.center,
          onChanged: (_) => onChanged(),
          decoration: const InputDecoration(isDense: true),
        ),
      );
}

/// Contest the result, with an optional note for the others (max 256 characters). Returns the note ('' = none).
class DisputeSheet extends StatefulWidget {
  const DisputeSheet({super.key});

  @override
  State<DisputeSheet> createState() => _DisputeSheetState();
}

class _DisputeSheetState extends State<DisputeSheet> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(24, 0, 24, 24 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.disputeTitle, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(l10n.disputeHint),
            const SizedBox(height: 12),
            TextField(
              controller: _note,
              decoration: InputDecoration(labelText: l10n.disputeNote),
              maxLength: 256,
              maxLines: 3,
              minLines: 1,
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
              onPressed: () => Navigator.pop(context, _note.text.trim()),
              child: Text(l10n.disputeResult),
            ),
          ],
        ),
      ),
    );
  }
}
