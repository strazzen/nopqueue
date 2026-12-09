import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../data/booking_models.dart';
import '../../data/models.dart';
import '../../l10n/app_localizations.dart';
import '../../theme.dart';

String _locale(BuildContext context) => Localizations.localeOf(context).toLanguageTag();

/// "mar 14 ott" in the UI language.
String shortDate(BuildContext context, String date) => DateFormat.MMMEd(_locale(context)).format(DateTime.parse(date));

/// "martedì 14 ottobre 2026" in the UI language.
String longDate(BuildContext context, String date) =>
    DateFormat.yMMMMEEEEd(_locale(context)).format(DateTime.parse(date));

String money(BuildContext context, double amount, String currency) =>
    NumberFormat.simpleCurrency(locale: _locale(context), name: currency).format(amount);

String sideText(AppLocalizations l10n, PlayingSide side) => switch (side) {
      PlayingSide.right => l10n.sideRight,
      PlayingSide.left => l10n.sideLeft,
      PlayingSide.both => l10n.sideBoth,
      PlayingSide.unspecified => l10n.sideUnspecified,
    };

String categoryText(AppLocalizations l10n, MatchCategory category) => switch (category) {
      MatchCategory.men => l10n.categoryMen,
      MatchCategory.women => l10n.categoryWomen,
      MatchCategory.mixed => l10n.categoryMixed,
      MatchCategory.any => l10n.categoryAny,
    };

/// Why I can't join because of the category ("men only", …).
String categoryRuleText(AppLocalizations l10n, MatchCategory category) => switch (category) {
      MatchCategory.men => l10n.categoryRuleMen,
      MatchCategory.women => l10n.categoryRuleWomen,
      _ => l10n.categoryRuleMixed,
    };

String levelRangeText(AppLocalizations l10n, Booking booking) =>
    l10n.levelRange(booking.minLevel!.toStringAsFixed(1), booking.maxLevel!.toStringAsFixed(1));

/// A booking in a list: club and court, day and time, type and players.
class BookingCard extends StatelessWidget {
  const BookingCard({
    super.key,
    required this.clubName,
    required this.booking,
    required this.onTap,
    this.isOrganizer = false,
    this.levelFits,
    this.note,
    this.noteHighlight = false,
  });

  final String clubName;
  final Booking booking;
  final VoidCallback onTap;
  final bool isOrganizer;

  /// For open matches I could join: whether I fit its level range and category (null = don't show).
  final bool? levelFits;

  /// An extra tag, e.g. the result to enter or "Won 6-4 6-3".
  final String? note;
  final bool noteHighlight;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final open = booking.isOpenMatch;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 56,
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  gradient: open ? NopQueueColors.gradient : null,
                  color: open ? null : scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    Text(hhmm(booking.start),
                        style: text.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700, color: open ? Colors.white : scheme.onPrimaryContainer)),
                    Text('${booking.occupiedSeats}/4',
                        style: text.labelSmall?.copyWith(color: open ? Colors.white : scheme.onPrimaryContainer)),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('$clubName · ${booking.courtName}', style: text.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 2),
                    Text('${shortDate(context, booking.date)} · ${timeRange(booking.start, booking.end)}', style: text.bodySmall),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        _Tag(open ? l10n.openMatch : l10n.privateBooking),
                        if (isOrganizer) _Tag(l10n.organizer),
                        if (booking.category != MatchCategory.any) _Tag(categoryText(l10n, booking.category)),
                        if (booking.hasLevelRange) _Tag(levelRangeText(l10n, booking)),
                        if (booking.wantedSide != null) _Tag(l10n.lookingForSide(sideText(l10n, booking.wantedSide!))),
                        if (levelFits != null)
                          _Tag(levelFits! ? l10n.levelFits : l10n.levelDoesntFit, highlight: levelFits!),
                        if (note != null) _Tag(note!, highlight: noteHighlight),
                      ],
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.label, {this.highlight = false});

  final String label;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: highlight ? NopQueueColors.teal.withValues(alpha: 0.18) : scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(label, style: Theme.of(context).textTheme.labelSmall),
    );
  }
}
