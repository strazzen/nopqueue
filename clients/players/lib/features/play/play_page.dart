import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../l10n/app_localizations.dart';
import '../../state.dart';
import '../../widgets/common.dart';
import 'booking_widgets.dart';

/// Home of the app: my next matches, the open matches of my clubs, and "Book a court".
class PlayPage extends ConsumerWidget {
  const PlayPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final mine = ref.watch(myBookingsProvider);
    final open = ref.watch(openMatchesProvider);
    final toDo = (ref.watch(pastBookingsProvider).value ?? const []).where((b) => b.booking.resultToDo).toList();
    final myId = ref.watch(profileProvider).value?.playerId;
    // Clubs where a required document is missing: no booking there until it is uploaded.
    final documentProblems = (ref.watch(myClubDocumentsProvider).value ?? const []).where((c) => c.isBlocked).toList();

    Future<void> refresh() async {
      refreshBookings(ref);
      ref.invalidate(myClubDocumentsProvider);
      ref.invalidate(myClubsProvider);
      await Future.wait([
        ref.read(myBookingsProvider.future),
        ref.read(openMatchesProvider.future),
        ref.read(pastBookingsProvider.future),
      ]);
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.playTitle)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.go('/play/book'),
        icon: const Icon(Icons.add),
        label: Text(l10n.bookCourt),
      ),
      body: RefreshIndicator(
        onRefresh: refresh,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          children: [
            for (final club in documentProblems)
              Card(
                color: Theme.of(context).colorScheme.errorContainer,
                child: ListTile(
                  leading: Icon(Icons.error_outline, color: Theme.of(context).colorScheme.onErrorContainer),
                  title: Text(l10n.documentsMissingTitle(club.clubName)),
                  subtitle: Text(l10n.documentsMissingBody),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.go('/profile/documents'),
                ),
              ),
            if (toDo.isNotEmpty) ...[
              _SectionTitle(l10n.resultsToDo),
              for (final item in toDo)
                BookingCard(
                  clubName: item.clubName,
                  booking: item.booking,
                  isOrganizer: item.isOrganizer,
                  note: item.booking.canReviewResult ? l10n.resultToReview : l10n.resultToEnter,
                  noteHighlight: true,
                  onTap: () => context.go('/play/booking/${item.booking.id}'),
                ),
              const SizedBox(height: 16),
            ],
            _SectionTitle(l10n.myMatches),
            mine.when(
              loading: () => const Padding(padding: EdgeInsets.all(24), child: LoadingView()),
              error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(myBookingsProvider)),
              data: (list) => list.isEmpty
                  ? _Hint(l10n.noUpcoming)
                  : Column(
                      children: [
                        for (final item in list)
                          BookingCard(
                            clubName: item.clubName,
                            booking: item.booking,
                            isOrganizer: item.isOrganizer,
                            onTap: () => context.go('/play/booking/${item.booking.id}'),
                          ),
                      ],
                    ),
            ),
            const SizedBox(height: 16),
            _SectionTitle(l10n.openMatches),
            open.when(
              loading: () => const Padding(padding: EdgeInsets.all(24), child: LoadingView()),
              error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(openMatchesProvider)),
              data: (list) {
                // Matches I'm already in are under "My matches".
                final joinable = list.where((m) => myId == null || m.booking.seatOf(myId) == null).toList();
                return joinable.isEmpty
                    ? _Hint(l10n.noOpenMatches)
                    : Column(
                        children: [
                          for (final match in joinable)
                            BookingCard(
                              clubName: match.clubName,
                              booking: match.booking,
                              levelFits: match.booking.hasRequirements ? match.fits : null,
                              onTap: () => context.go('/play/booking/${match.booking.id}'),
                            ),
                        ],
                      );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text, style: Theme.of(context).textTheme.titleMedium),
      );
}

class _Hint extends StatelessWidget {
  const _Hint(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text(text, style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant)),
      );
}
