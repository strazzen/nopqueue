import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/booking_models.dart';
import '../../data/models.dart';
import '../../l10n/app_localizations.dart';
import '../../state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../messages/chat_page.dart';
import 'booking_widgets.dart';
import 'match_result_widgets.dart';

/// A booking as I see it: one of mine, or an open match of one of my clubs.
class _Viewed {
  const _Viewed({required this.clubName, required this.booking, this.isOrganizer = false, this.myLevel});

  final String clubName;
  final Booking booking;
  final bool isOrganizer;
  final double? myLevel;
}

class BookingDetailPage extends ConsumerStatefulWidget {
  const BookingDetailPage({super.key, required this.bookingId});

  final String bookingId;

  @override
  ConsumerState<BookingDetailPage> createState() => _BookingDetailPageState();
}

class _BookingDetailPageState extends ConsumerState<BookingDetailPage> {
  bool _busy = false;

  /// A booking just made may not be in the lists yet: reload them once before giving up.
  bool _reloaded = false;

  Future<void> _run(Future<void> Function() action, String done, {required String conflict, bool leavePage = false}) async {
    setState(() => _busy = true);
    try {
      await action();
      refreshBookings(ref);
      if (!mounted) return;
      showMessage(context, done);
      if (leavePage) context.go('/play');
    } catch (e) {
      if (mounted) showMessage(context, errorMessage(context, e, conflict: conflict), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _confirm(String title, String body, String confirmLabel, String keepLabel) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(keepLabel)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(confirmLabel)),
        ],
      ),
    );
    return ok == true;
  }

  _Viewed? _find() {
    // Fetched by id: past and cancelled bookings too (from the history or a push), with the result.
    final one = ref.watch(myBookingProvider(widget.bookingId)).value;
    if (one != null) return _Viewed(clubName: one.clubName, booking: one.booking, isOrganizer: one.isOrganizer);
    final mine = ref.watch(myBookingsProvider).value ?? const [];
    for (final item in mine) {
      if (item.booking.id == widget.bookingId) {
        return _Viewed(clubName: item.clubName, booking: item.booking, isOrganizer: item.isOrganizer);
      }
    }
    final open = ref.watch(openMatchesProvider).value ?? const [];
    for (final match in open) {
      if (match.booking.id == widget.bookingId) {
        return _Viewed(clubName: match.clubName, booking: match.booking, myLevel: match.myLevel);
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final loading = ref.watch(myBookingsProvider).isLoading ||
        ref.watch(openMatchesProvider).isLoading ||
        ref.watch(myBookingProvider(widget.bookingId)).isLoading;
    final viewed = _find();
    final myId = ref.watch(profileProvider).value?.playerId;
    final myGender = ref.watch(profileProvider).value?.gender;

    if (viewed == null && !loading && !_reloaded) {
      _reloaded = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref.invalidate(myBookingsProvider);
        ref.invalidate(openMatchesProvider);
        ref.invalidate(myBookingProvider(widget.bookingId));
      });
      return Scaffold(appBar: AppBar(title: Text(l10n.bookingTitle)), body: const LoadingView());
    }

    if (viewed == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.bookingTitle)),
        body: loading
            ? const LoadingView()
            : EmptyView(
                icon: Icons.event_busy,
                title: l10n.bookingGone,
                body: '',
                action: OutlinedButton(onPressed: () => context.go('/play'), child: Text(l10n.close)),
              ),
      );
    }

    final booking = viewed.booking;
    final mySeat = myId == null ? null : booking.seatOf(myId);
    // A cancelled booking (seen from the history) only shows what it was.
    final started = booking.hasStarted || !booking.isConfirmed;
    final canJoin = mySeat == null && booking.isOpenMatch && booking.hasFreeSeats && !started;
    final levelOk = booking.levelFits(viewed.myLevel);
    final categoryOk = booking.categoryFits(myGender);
    final mySide = ref.watch(profileProvider).value?.side ?? PlayingSide.unspecified;

    return Scaffold(
      appBar: AppBar(title: Text(booking.isOpenMatch ? l10n.openMatch : l10n.privateBooking)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _Header(clubName: viewed.clubName, booking: booking),
          if (!booking.isConfirmed) ...[
            const SizedBox(height: 12),
            Text(l10n.matchWasCancelled, style: TextStyle(color: Theme.of(context).colorScheme.error, fontWeight: FontWeight.w600)),
          ],
          const SizedBox(height: 16),
          if (booking.isConfirmed && (booking.result != null || booking.canEnterResult)) ...[
            MatchResultCard(
              booking: booking,
              myPosition: mySeat?.position,
              busy: _busy,
              onEnter: () => _enterResult(booking, mySeat!.position),
              onConfirm: () => _run(() => ref.read(bookingsApiProvider).confirmResult(booking.id), l10n.resultConfirmedToast,
                  conflict: l10n.resultConflict),
              onDispute: () => _disputeResult(booking),
            ),
            const SizedBox(height: 16),
          ],
          Card(
            child: Column(
              children: [
                for (final seat in booking.seats)
                  _SeatTile(
                    booking: booking,
                    seat: seat,
                    isMe: seat.playerId != null && seat.playerId == myId,
                    canFill: viewed.isOrganizer && seat.isEmpty && !started && !_busy,
                    onFill: () => _fillSeat(booking, seat),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _Totals(booking: booking, mySeat: mySeat),
          const SizedBox(height: 24),
          if (canJoin) ...[
            if (!levelOk)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  l10n.levelRequired(booking.minLevel!.toStringAsFixed(1), booking.maxLevel!.toStringAsFixed(1)),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            if (categoryOk && booking.wantedSide != null && !booking.sideFits(mySide))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(l10n.sideHint(sideText(l10n, booking.wantedSide!))),
              ),
            if (!categoryOk)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(categoryRuleText(l10n, booking.category), style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
            FilledButton.icon(
              onPressed: _busy || !levelOk || !categoryOk
                  ? null
                  : () => _run(() => ref.read(bookingsApiProvider).join(booking.id), l10n.joinedMatch,
                      conflict: l10n.joinConflict),
              icon: const Icon(Icons.group_add),
              label: Text(l10n.joinMatch),
            ),
          ],
          if (mySeat != null) ...[
            OutlinedButton.icon(
              onPressed: () => openConversation(context, ref, (api) => api.startMatch(booking.id)),
              icon: const Icon(Icons.forum_outlined),
              label: Text(l10n.matchChat),
            ),
            const SizedBox(height: 8),
          ],
          if (mySeat != null && !viewed.isOrganizer && booking.isOpenMatch && !started)
            OutlinedButton.icon(
              onPressed: _busy
                  ? null
                  : () async {
                      if (!await _confirm(l10n.leaveMatch, l10n.leaveMatchConfirm, l10n.leaveMatch, l10n.stayInMatch)) return;
                      await _run(() => ref.read(bookingsApiProvider).leave(booking.id), l10n.leftMatch,
                          conflict: l10n.tooLateConflict, leavePage: true);
                    },
              icon: const Icon(Icons.logout),
              label: Text(l10n.leaveMatch),
            ),
          if (viewed.isOrganizer && !started) ...[
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _changeCategory(booking),
              icon: const Icon(Icons.wc),
              label: Text('${l10n.whoPlays}: ${categoryText(l10n, booking.category)}'),
            ),
            const SizedBox(height: 8),
            if (booking.isOpenMatch) ...[
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _changeWantedSide(booking),
                icon: const Icon(Icons.swap_horiz),
                label: Text('${l10n.wantedSide}: ${booking.wantedSide == null ? l10n.anySide : sideText(l10n, booking.wantedSide!)}'),
              ),
              const SizedBox(height: 8),
            ],
          ],
          if (viewed.isOrganizer && !started)
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
              onPressed: _busy
                  ? null
                  : () async {
                      if (!await _confirm(l10n.cancelBooking, l10n.cancelBookingConfirm, l10n.cancelBooking, l10n.keepBooking)) return;
                      await _run(() => ref.read(bookingsApiProvider).cancel(booking.id), l10n.bookingCancelled,
                          conflict: l10n.tooLateConflict, leavePage: true);
                    },
              icon: const Icon(Icons.event_busy),
              label: Text(l10n.cancelBooking),
            ),
        ],
      ),
    );
  }

  Future<void> _enterResult(Booking booking, int myPosition) async {
    final l10n = AppLocalizations.of(context);
    final input = await showModalBottomSheet<ResultInput>(
      context: context,
      useRootNavigator: true, // above the tab bar, so the sheet rises with the keyboard
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => ResultSheet(booking: booking, myPosition: myPosition),
    );
    if (input == null) return;
    await _run(
      () => ref.read(bookingsApiProvider).setResult(booking.id, input.teamA, input.teamB, input.sets),
      l10n.resultSaved,
      conflict: l10n.resultConflict,
    );
  }

  Future<void> _disputeResult(Booking booking) async {
    final l10n = AppLocalizations.of(context);
    final note = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const DisputeSheet(),
    );
    if (note == null) return;
    await _run(
      () => ref.read(bookingsApiProvider).disputeResult(booking.id, note.isEmpty ? null : note),
      l10n.resultDisputedToast,
      conflict: l10n.resultConflict,
    );
  }

  Future<void> _changeCategory(Booking booking) async {
    final l10n = AppLocalizations.of(context);
    final picked = await showDialog<MatchCategory>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(l10n.whoPlays),
        children: [
          for (final c in MatchCategory.values)
            ListTile(
              title: Text(categoryText(l10n, c)),
              trailing: c == booking.category ? const Icon(Icons.check) : null,
              // Only the categories the players already in fit.
              enabled: categoryAllows(c, booking.occupantGenders),
              onTap: () => Navigator.pop(context, c),
            ),
        ],
      ),
    );
    if (picked == null || picked == booking.category) return;
    await _run(() => ref.read(bookingsApiProvider).setCategory(booking.id, picked), l10n.categoryChanged,
        conflict: l10n.categoryConflict);
  }

  Future<void> _changeWantedSide(Booking booking) async {
    final l10n = AppLocalizations.of(context);
    // A record, so "any side" (null) is a choice and not a dismissed dialog.
    final picked = await showDialog<({PlayingSide? side})>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(l10n.wantedSide),
        children: [
          for (final side in [null, PlayingSide.right, PlayingSide.left])
            ListTile(
              title: Text(side == null ? l10n.anySide : sideText(l10n, side)),
              trailing: side == booking.wantedSide ? const Icon(Icons.check) : null,
              onTap: () => Navigator.pop(context, (side: side)),
            ),
        ],
      ),
    );
    if (picked == null || picked.side == booking.wantedSide) return;
    await _run(() => ref.read(bookingsApiProvider).setWantedSide(booking.id, picked.side), l10n.wantedSideChanged,
        conflict: l10n.tooLateConflict);
  }

  Future<void> _fillSeat(Booking booking, BookingSeat seat) async {
    final l10n = AppLocalizations.of(context);
    final choice = await showModalBottomSheet<_SeatChoice>(
      context: context,
      useRootNavigator: true, // above the tab bar, so the sheet rises with the keyboard
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _FillSeatSheet(booking: booking),
    );
    if (choice == null) return;
    await _run(
      () => ref.read(bookingsApiProvider).setSeat(booking.id, seat.position,
          playerId: choice.playerId, guestName: choice.guestName, guestGender: choice.guestGender),
      l10n.seatAdded,
      conflict: l10n.seatConflict,
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.clubName, required this.booking});

  final String clubName;
  final Booking booking;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(gradient: NopQueueColors.gradient, borderRadius: BorderRadius.circular(18)),
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: Colors.white),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(clubName, style: text.labelLarge?.copyWith(color: Colors.white70)),
            Text(booking.courtName, style: text.headlineSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text(longDate(context, booking.date), style: text.bodyLarge?.copyWith(color: Colors.white)),
            Text(timeRange(booking.start, booking.end),
                style: text.titleLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w600)),
            if (booking.hasLevelRange) ...[
              const SizedBox(height: 6),
              Text(levelRangeText(l10n, booking), style: text.bodyMedium?.copyWith(color: Colors.white)),
            ],
            if (booking.category != MatchCategory.any) ...[
              const SizedBox(height: 4),
              Text(categoryText(l10n, booking.category), style: text.bodyMedium?.copyWith(color: Colors.white)),
            ],
            if (booking.wantedSide != null) ...[
              const SizedBox(height: 4),
              Text(l10n.lookingForSide(sideText(l10n, booking.wantedSide!)),
                  style: text.bodyMedium?.copyWith(color: Colors.white)),
            ],
          ],
        ),
      ),
    );
  }
}

class _SeatTile extends StatelessWidget {
  const _SeatTile({
    required this.booking,
    required this.seat,
    required this.isMe,
    required this.canFill,
    required this.onFill,
  });

  final Booking booking;
  final BookingSeat seat;
  final bool isMe;
  final bool canFill;
  final VoidCallback onFill;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final name = switch (seat.kind) {
      SeatKind.empty => l10n.seatEmpty,
      SeatKind.anonymous => seat.name ?? l10n.guest,
      SeatKind.player => seat.name ?? '—',
    };
    final details = [
      if (seat.position == 0) l10n.organizer,
      if (seat.kind == SeatKind.anonymous) l10n.guest,
      if (seat.gender != null) seat.gender == Gender.male ? l10n.male : l10n.female,
      if (seat.side != PlayingSide.unspecified) sideText(l10n, seat.side),
      if (seat.isMember) l10n.member,
    ].join(' · ');

    return ListTile(
      leading: CircleAvatar(
        backgroundColor: seat.isEmpty ? scheme.surfaceContainerHighest : (isMe ? NopQueueColors.teal : NopQueueColors.blue),
        foregroundColor: seat.isEmpty ? scheme.onSurfaceVariant : Colors.white,
        child: seat.isEmpty ? const Icon(Icons.person_outline) : Text(name.characters.first.toUpperCase()),
      ),
      title: Text(isMe ? '$name (${l10n.you})' : name,
          style: TextStyle(color: seat.isEmpty ? scheme.onSurfaceVariant : null)),
      subtitle: details.isEmpty ? null : Text(details),
      trailing: canFill
          ? FilledButton.tonal(
              style: FilledButton.styleFrom(minimumSize: const Size(72, 36)),
              onPressed: onFill,
              child: Text(l10n.addPlayer),
            )
          : Text(money(context, seat.amount, booking.currency)),
    );
  }
}

class _Totals extends StatelessWidget {
  const _Totals({required this.booking, required this.mySeat});

  final Booking booking;
  final BookingSeat? mySeat;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (mySeat != null)
              Row(children: [
                Expanded(child: Text(l10n.myShare, style: text.titleMedium)),
                Text(money(context, mySeat!.amount, booking.currency),
                    style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              ]),
            Row(children: [
              Expanded(child: Text(l10n.courtTotal)),
              Text(money(context, booking.total, booking.currency)),
            ]),
            if (!booking.isOpenMatch && booking.hasFreeSeats) ...[
              const SizedBox(height: 6),
              Text(l10n.emptyCharged, style: text.bodySmall),
            ],
          ],
        ),
      ),
    );
  }
}

class _SeatChoice {
  const _SeatChoice({this.playerId, this.guestName, this.guestGender});

  final String? playerId;
  final String? guestName;
  final Gender? guestGender;
}

/// Pick a club mate not yet in the booking, or a guest without an account (optional name).
class _FillSeatSheet extends ConsumerStatefulWidget {
  const _FillSeatSheet({required this.booking});

  final Booking booking;

  @override
  ConsumerState<_FillSeatSheet> createState() => _FillSeatSheetState();
}

class _FillSeatSheetState extends ConsumerState<_FillSeatSheet> {
  bool _guest = false;
  Gender? _guestGender;
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final inBooking = widget.booking.seats.map((s) => s.playerId).whereType<String>().toSet();
    final mates = ref.watch(clubMatesProvider(widget.booking.clubId));
    final booking = widget.booking;
    // In a men's, women's or mixed match the guest's sex is needed.
    final needsGender = booking.category != MatchCategory.any;
    final guestOk = !needsGender || (_guestGender != null && booking.categoryFits(_guestGender));

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(24, 0, 24, 24 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.addPlayerTitle, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            SegmentedButton<bool>(
              segments: [
                ButtonSegment(value: false, label: Text(l10n.clubMate), icon: const Icon(Icons.people_outline)),
                ButtonSegment(value: true, label: Text(l10n.guestNoAccount), icon: const Icon(Icons.person_add_alt)),
              ],
              selected: {_guest},
              onSelectionChanged: (v) => setState(() => _guest = v.first),
            ),
            const SizedBox(height: 16),
            if (_guest) ...[
              TextField(
                controller: _name,
                decoration: InputDecoration(labelText: l10n.guestName),
                textCapitalization: TextCapitalization.words,
                maxLength: 64,
              ),
              SegmentedButton<Gender>(
                emptySelectionAllowed: true,
                segments: [
                  ButtonSegment(value: Gender.male, label: Text(l10n.male), enabled: booking.categoryFits(Gender.male) || !needsGender),
                  ButtonSegment(value: Gender.female, label: Text(l10n.female), enabled: booking.categoryFits(Gender.female) || !needsGender),
                ],
                selected: {?_guestGender},
                onSelectionChanged: (v) => setState(() => _guestGender = v.firstOrNull),
              ),
              if (needsGender) ...[
                const SizedBox(height: 4),
                Text('${categoryText(l10n, booking.category)} · ${l10n.guestGenderNeeded}', style: Theme.of(context).textTheme.bodySmall),
              ],
              const SizedBox(height: 12),
              FilledButton(
                onPressed: guestOk
                    ? () => Navigator.pop(
                        context,
                        _SeatChoice(guestName: _name.text.trim().isEmpty ? null : _name.text.trim(), guestGender: _guestGender),
                      )
                    : null,
                child: Text(l10n.addPlayer),
              ),
            ] else
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.45),
                child: mates.when(
                  loading: () => const Padding(padding: EdgeInsets.all(24), child: LoadingView()),
                  error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(clubMatesProvider(widget.booking.clubId))),
                  data: (list) {
                    // Only mates the category lets in.
                    final available =
                        list.where((m) => !inBooking.contains(m.playerId) && booking.categoryFits(m.gender)).toList();
                    if (available.isEmpty) return Padding(padding: const EdgeInsets.all(8), child: Text(l10n.noMates));
                    return ListView(
                      shrinkWrap: true,
                      children: [
                        for (final mate in available)
                          ListTile(
                            leading: CircleAvatar(child: Text(mate.firstName.characters.first.toUpperCase())),
                            title: Text(mate.fullName),
                            subtitle: mate.nickname == null ? null : Text('“${mate.nickname}”'),
                            onTap: () => Navigator.pop(context, _SeatChoice(playerId: mate.playerId)),
                          ),
                      ],
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
