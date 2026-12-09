import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/booking_models.dart';
import '../../l10n/app_localizations.dart';
import '../../state.dart';
import '../../widgets/common.dart';
import '../play/booking_widgets.dart';

/// My played matches, most recent first, with the result from my side (won/lost and the score).
class PlayedMatchesPage extends ConsumerWidget {
  const PlayedMatchesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final past = ref.watch(pastBookingsProvider);
    final stats = ref.watch(myMatchStatsProvider).value;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.playedMatchesTitle)),
      body: past.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(pastBookingsProvider)),
        data: (list) {
          final played = list.where((b) => b.booking.isConfirmed && b.booking.hasStarted).toList();
          return RefreshIndicator(
            onRefresh: () async {
              refreshBookings(ref);
              await ref.read(pastBookingsProvider.future);
            },
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (stats != null && stats.played > 0) ...[
                  _StatsRow(stats: stats),
                  const SizedBox(height: 16),
                ],
                if (played.isEmpty)
                  EmptyView(icon: Icons.sports_tennis, title: l10n.noPlayedMatches, body: '')
                else
                  for (final item in played)
                    BookingCard(
                      clubName: item.clubName,
                      booking: item.booking,
                      isOrganizer: item.isOrganizer,
                      note: _note(l10n, item),
                      noteHighlight: item.booking.result?.isConfirmed == true && item.booking.result!.wonBy(item.myPosition) == true,
                      onTap: () => context.go('/play/booking/${item.booking.id}'),
                    ),
              ],
            ),
          );
        },
      ),
    );
  }

  static String _note(AppLocalizations l10n, MyBooking item) {
    final result = item.booking.result;
    if (result == null) return item.booking.canEnterResult ? l10n.resultToEnter : l10n.noResult;
    if (!result.isConfirmed) return item.booking.canReviewResult ? l10n.resultToReview : l10n.resultPending;
    final score = result.scoreFor(item.myPosition);
    return result.wonBy(item.myPosition) == true ? l10n.matchWon(score) : l10n.matchLost(score);
  }
}

class _StatsRow extends StatelessWidget {
  const _StatsRow({required this.stats});

  final MyMatchStats stats;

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
            Text(l10n.matchStats(stats.played, stats.won, stats.lost), style: text.titleMedium),
            if (stats.winPercent != null) ...[
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(value: stats.winPercent! / 100, minHeight: 8),
              ),
              const SizedBox(height: 6),
              Text(l10n.winRate(stats.winPercent!.round()), style: text.bodySmall),
            ],
          ],
        ),
      ),
    );
  }
}
