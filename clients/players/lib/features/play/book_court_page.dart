import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../data/booking_models.dart';
import '../../data/models.dart';
import '../../l10n/app_localizations.dart';
import '../../state.dart';
import '../../widgets/common.dart';
import 'booking_widgets.dart';

/// Pick a club and a day, then a free slot of a court. The club checks the advance window.
class BookCourtPage extends ConsumerStatefulWidget {
  const BookCourtPage({super.key});

  @override
  ConsumerState<BookCourtPage> createState() => _BookCourtPageState();
}

class _BookCourtPageState extends ConsumerState<BookCourtPage> {
  static const _daysShown = 14;

  String? _clubId;
  late String _date = isoDate(DateTime.now());

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final clubs = ref.watch(myClubsProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.bookCourt)),
      body: clubs.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(myClubsProvider)),
        data: (all) {
          final active = all.where((c) => c.isActive).toList();
          if (active.isEmpty) {
            return EmptyView(
              icon: Icons.sports_tennis,
              title: l10n.noLinkedClubs,
              body: l10n.noClubsBody,
              action: FilledButton.icon(
                onPressed: () => context.go('/find'),
                icon: const Icon(Icons.search),
                label: Text(l10n.findClubs),
              ),
            );
          }
          final club = active.firstWhere((c) => c.clubId == _clubId, orElse: () => active.first);
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: DropdownButtonFormField<String>(
                  initialValue: club.clubId,
                  decoration: InputDecoration(labelText: l10n.chooseClub, prefixIcon: const Icon(Icons.sports_tennis)),
                  items: [for (final c in active) DropdownMenuItem(value: c.clubId, child: Text(c.clubName))],
                  onChanged: (id) => setState(() => _clubId = id),
                ),
              ),
              _DayStrip(days: _daysShown, selected: _date, onSelected: (d) => setState(() => _date = d)),
              Expanded(child: _Board(club: club, date: _date)),
            ],
          );
        },
      ),
    );
  }
}

class _DayStrip extends StatelessWidget {
  const _DayStrip({required this.days, required this.selected, required this.onSelected});

  final int days;
  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).toLanguageTag();
    final today = DateTime.now();
    return SizedBox(
      height: 76,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        itemCount: days,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final day = DateTime(today.year, today.month, today.day + i);
          final iso = isoDate(day);
          return ChoiceChip(
            selected: iso == selected,
            onSelected: (_) => onSelected(iso),
            label: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(DateFormat.E(locale).format(day), style: Theme.of(context).textTheme.labelSmall),
                Text('${day.day}', style: const TextStyle(fontWeight: FontWeight.w700)),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Board extends ConsumerWidget {
  const _Board({required this.club, required this.date});

  final MyClub club;
  final String date;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final key = (clubId: club.clubId, date: date);
    final day = ref.watch(clubDayProvider(key));

    return day.when(
      loading: () => const LoadingView(),
      error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(clubDayProvider(key))),
      data: (courts) => courts.isEmpty
          ? EmptyView(icon: Icons.event_busy, title: l10n.noCourtsDay, body: '')
          : RefreshIndicator(
              onRefresh: () => ref.refresh(clubDayProvider(key).future),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                children: [
                  for (final court in courts) _CourtCard(club: club, date: date, court: court),
                ],
              ),
            ),
    );
  }
}

class _CourtCard extends StatelessWidget {
  const _CourtCard({required this.club, required this.date, required this.court});

  final MyClub club;
  final String date;
  final DayCourt court;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(child: Text(court.courtName, style: Theme.of(context).textTheme.titleMedium)),
              Text("${court.slotDurationMinutes}'", style: Theme.of(context).textTheme.labelMedium),
            ]),
            const SizedBox(height: 10),
            if (court.slots.isEmpty)
              Text(l10n.closed)
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final slot in court.slots) _slotChip(context, l10n, slot, slot.isPast),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _slotChip(BuildContext context, AppLocalizations l10n, DaySlot slot, bool past) {
    final time = hhmm(slot.start);
    final booking = slot.booking;
    if (slot.isClosed) {
      return Chip(avatar: const Icon(Icons.lock_outline, size: 16), label: Text('$time · ${l10n.closed}'));
    }
    if (booking != null) {
      final open = booking.type == BookingType.openMatch;
      final label = booking.isMine
          ? l10n.yours
          : open
              ? l10n.openShort(booking.occupiedSeats)
              : l10n.taken;
      final tappable = booking.isMine || (open && booking.occupiedSeats < 4 && !past);
      return ActionChip(
        avatar: Icon(booking.isMine ? Icons.star : open ? Icons.group_add_outlined : Icons.block, size: 16),
        label: Text('$time · $label'),
        onPressed: tappable ? () => context.go('/play/booking/${booking.id}') : null,
      );
    }
    // A free slot whose time has passed can't be booked any more: say so instead of "free".
    return ActionChip(
      avatar: Icon(past ? Icons.history : Icons.add, size: 16, color: past ? null : Theme.of(context).colorScheme.primary),
      label: Text('$time · ${past ? l10n.slotPast : l10n.free}'),
      onPressed: past ? null : () => _openBookSheet(context, slot),
    );
  }

  Future<void> _openBookSheet(BuildContext context, DaySlot slot) => showModalBottomSheet<void>(
        context: context,
        useRootNavigator: true, // above the tab bar, so the sheet rises with the keyboard
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => _BookSheet(club: club, court: court, date: date, slot: slot),
      );
}

/// Confirm a slot: private booking or open match (with an optional level range).
class _BookSheet extends ConsumerStatefulWidget {
  const _BookSheet({required this.club, required this.court, required this.date, required this.slot});

  final MyClub club;
  final DayCourt court;
  final String date;
  final DaySlot slot;

  @override
  ConsumerState<_BookSheet> createState() => _BookSheetState();
}

class _BookSheetState extends ConsumerState<_BookSheet> {
  BookingType _type = BookingType.private;
  MatchCategory _category = MatchCategory.any;
  PlayingSide? _wantedSide;
  double? _min;
  double? _max;
  bool _busy = false;

  bool get _rangeValid => (_min == null && _max == null) || (_min != null && _max != null && _min! <= _max!);

  Future<void> _book() async {
    setState(() => _busy = true);
    final l10n = AppLocalizations.of(context);
    try {
      final open = _type == BookingType.openMatch;
      final id = await ref.read(bookingsApiProvider).book(
            clubId: widget.club.clubId,
            courtId: widget.court.courtId,
            date: widget.date,
            start: widget.slot.start,
            type: _type,
            minLevel: open ? _min : null,
            maxLevel: open ? _max : null,
            category: _category,
            wantedSide: open ? _wantedSide : null,
          );
      refreshBookings(ref);
      if (!mounted) return;
      Navigator.pop(context);
      showMessage(context, l10n.booked);
      context.go('/play/booking/$id');
    } catch (e) {
      if (mounted) showMessage(context, errorMessage(context, e, conflict: l10n.bookConflict), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final open = _type == BookingType.openMatch;
    // I play too: only the categories I fit (men's for men, women's for women, mixed, anyone).
    final myGender = ref.watch(profileProvider).value?.gender;
    final categories = MatchCategory.values.where((c) => categoryAllows(c, [myGender])).toList();

    DropdownButtonFormField<double?> levelField(String label, double? value, ValueChanged<double?> onChanged) =>
        DropdownButtonFormField<double?>(
          initialValue: value,
          decoration: InputDecoration(labelText: label),
          items: [
            DropdownMenuItem(value: null, child: Text(l10n.anyLevel)),
            for (final l in playingLevels) DropdownMenuItem(value: l, child: Text(l.toStringAsFixed(1))),
          ],
          onChanged: onChanged,
        );

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(24, 0, 24, 24 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.bookSlotTitle(widget.court.courtName), style: text.titleLarge),
            const SizedBox(height: 4),
            Text('${widget.club.clubName} · ${longDate(context, widget.date)} · ${timeRange(widget.slot.start, widget.slot.end)}'),
            const SizedBox(height: 16),
            SegmentedButton<BookingType>(
              segments: [
                ButtonSegment(value: BookingType.private, label: Text(l10n.privateBooking), icon: const Icon(Icons.lock_outline)),
                ButtonSegment(value: BookingType.openMatch, label: Text(l10n.openMatch), icon: const Icon(Icons.group_add_outlined)),
              ],
              selected: {_type},
              onSelectionChanged: (v) => setState(() => _type = v.first),
            ),
            const SizedBox(height: 8),
            Text(open ? l10n.openMatchHint : l10n.privateHint, style: text.bodySmall),
            const SizedBox(height: 16),
            DropdownButtonFormField<MatchCategory>(
              initialValue: _category,
              decoration: InputDecoration(labelText: l10n.whoPlays, helperText: l10n.whoPlaysHint, helperMaxLines: 3),
              items: [
                for (final c in categories) DropdownMenuItem(value: c, child: Text(categoryText(l10n, c))),
              ],
              onChanged: (v) => setState(() => _category = v ?? MatchCategory.any),
            ),
            if (open) ...[
              const SizedBox(height: 16),
              Text(l10n.levelRangeOptional, style: text.labelLarge),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(child: levelField(l10n.minLevel, _min, (v) => setState(() => _min = v))),
                const SizedBox(width: 12),
                Expanded(child: levelField(l10n.maxLevel, _max, (v) => setState(() => _max = v))),
              ]),
              if (!_rangeValid) ...[
                const SizedBox(height: 6),
                Text(l10n.levelRangeInvalid, style: text.bodySmall?.copyWith(color: Theme.of(context).colorScheme.error)),
              ],
              const SizedBox(height: 16),
              DropdownButtonFormField<PlayingSide?>(
                initialValue: _wantedSide,
                decoration: InputDecoration(labelText: l10n.wantedSide, helperText: l10n.wantedSideHint, helperMaxLines: 3),
                items: [
                  DropdownMenuItem(value: null, child: Text(l10n.anySide)),
                  DropdownMenuItem(value: PlayingSide.right, child: Text(l10n.sideRight)),
                  DropdownMenuItem(value: PlayingSide.left, child: Text(l10n.sideLeft)),
                ],
                onChanged: (v) => setState(() => _wantedSide = v),
              ),
            ],
            const SizedBox(height: 12),
            Text(l10n.priceAfterBooking, style: text.bodySmall),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy || (open && !_rangeValid) ? null : _book,
              child: _busy
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(l10n.book),
            ),
          ],
        ),
      ),
    );
  }
}
