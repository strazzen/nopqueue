import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';

import '../../core/assets.dart';
import '../../core/location.dart';
import '../../data/models.dart';
import '../../l10n/app_localizations.dart';
import '../../state.dart';
import '../../widgets/common.dart';
import 'consents_sheet.dart';

/// Every club on NopQueue; link to one choosing what it can see.
class FindClubsPage extends ConsumerStatefulWidget {
  const FindClubsPage({super.key});

  @override
  ConsumerState<FindClubsPage> createState() => _FindClubsPageState();
}

class _FindClubsPageState extends ConsumerState<FindClubsPage> {
  final _search = TextEditingController();
  Timer? _debounce;
  String _query = '';
  String? _joining;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () => setState(() => _query = value.trim()));
  }

  Future<void> _join(ClubDirectoryEntry club) async {
    final l10n = AppLocalizations.of(context);
    final consents = await showConsentsSheet(context, clubName: club.name, confirmLabel: l10n.join);
    if (consents == null || !mounted) return;
    setState(() => _joining = club.clubId);
    try {
      await ref.read(membersApiProvider).joinClub(club.clubId, shareEmail: consents.shareEmail, shareCards: consents.shareCards);
      refreshClubs(ref);
      if (!mounted) return;
      showMessage(context, l10n.joined(club.name));
      context.go('/clubs/${Uri.encodeComponent(club.clubId)}');
    } catch (e) {
      if (mounted) showMessage(context, errorMessage(context, e), error: true);
    } finally {
      if (mounted) setState(() => _joining = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final results = ref.watch(clubSearchProvider(_query));
    final location = ref.watch(myLocationProvider).value;
    final here = location?.point;
    // A new player lands here before linking to any club: tell them what to do.
    final noClubYet = ref.watch(myClubsProvider).value?.every((c) => !c.isActive) ?? false;
    double? kmTo(ClubDirectoryEntry club) =>
        here == null || !club.hasPosition ? null : distanceKm(here, GeoPoint(club.latitude!, club.longitude!));

    return Scaffold(
      appBar: AppBar(title: Text(l10n.findClubs)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              controller: _search,
              onChanged: _onChanged,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: l10n.searchClubs),
            ),
          ),
          if (noClubYet) const _WelcomeHint(),
          if (location?.problem != null) _LocationHint(problem: location!.problem!),
          Expanded(
            child: results.when(
              loading: () => const LoadingView(),
              error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(clubSearchProvider(_query))),
              data: (found) {
                if (found.isEmpty) return EmptyView(icon: Icons.search_off, title: l10n.noClubsFound, body: '');
                // Nearest first when the position is known; clubs without a position after, by name.
                final clubs = [...found]..sort((a, b) {
                    final da = kmTo(a), db = kmTo(b);
                    if (da != null && db != null) return da.compareTo(db);
                    if (da != null) return -1;
                    if (db != null) return 1;
                    return a.name.toLowerCase().compareTo(b.name.toLowerCase());
                  });
                return ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  itemCount: clubs.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, i) {
                    final club = clubs[i];
                    return _ClubCard(
                      club: club,
                      km: kmTo(club),
                      joining: _joining == club.clubId,
                      onJoin: _joining == null ? () => _join(club) : null,
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// A club of the search: cover photo, name, address and distance, courts, and the link button.
class _ClubCard extends StatelessWidget {
  const _ClubCard({required this.club, required this.km, required this.joining, required this.onJoin});

  final ClubDirectoryEntry club;
  final double? km;
  final bool joining;
  final VoidCallback? onJoin;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final cover = assetUrl(club.coverUrl);
    final place = [
      [club.address, club.city].whereType<String>().where((s) => s.trim().isNotEmpty).join(', '),
      if (km != null) formatDistance(context, km!),
    ].where((s) => s.isNotEmpty).join(' · ');
    final courts = club.courts == 0
        ? null
        : [l10n.clubCourts(club.courts), if (club.coveredCourts > 0) l10n.clubCoveredCourts(club.coveredCourts)].join(' · ');

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/club/${Uri.encodeComponent(club.clubId)}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 16 / 7,
              child: cover == null
                  ? _CoverPlaceholder(name: club.name)
                  : Image.network(cover, fit: BoxFit.cover, errorBuilder: (_, _, _) => _CoverPlaceholder(name: club.name)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 12, 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(club.name, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                        if (place.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          _InfoLine(icon: Icons.place_outlined, text: place, style: muted),
                        ],
                        if (courts != null) ...[
                          const SizedBox(height: 2),
                          _InfoLine(icon: Icons.sports_tennis, text: courts, style: muted),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (club.isLinked)
                    Chip(label: Text(l10n.linked), avatar: const Icon(Icons.check, size: 16))
                  else
                    FilledButton.tonal(
                      // The theme's buttons are full width: this one sizes to its label.
                      style: FilledButton.styleFrom(minimumSize: const Size(96, 40)),
                      onPressed: onJoin,
                      child: joining
                          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                          : Text(l10n.join),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.icon, required this.text, required this.style});

  final IconData icon;
  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(padding: const EdgeInsets.only(top: 2), child: Icon(icon, size: 16, color: style?.color)),
          const SizedBox(width: 6),
          Expanded(child: Text(text, style: style)),
        ],
      );
}

/// A club without a cover photo: its initial on the brand colours.
class _CoverPlaceholder extends StatelessWidget {
  const _CoverPlaceholder({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(gradient: LinearGradient(colors: [scheme.primaryContainer, scheme.secondaryContainer])),
      child: Center(
        child: Text(
          name.characters.first.toUpperCase(),
          style: Theme.of(context).textTheme.displaySmall?.copyWith(color: scheme.onPrimaryContainer, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

/// For a player not linked to any club yet, usually right after signing up.
class _WelcomeHint extends StatelessWidget {
  const _WelcomeHint();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final onColor = theme.colorScheme.onPrimaryContainer;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Card(
        margin: EdgeInsets.zero,
        color: theme.colorScheme.primaryContainer,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.waving_hand_outlined, color: onColor),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l10n.findClubsWelcomeTitle, style: theme.textTheme.titleSmall?.copyWith(color: onColor)),
                    const SizedBox(height: 4),
                    Text(l10n.findClubsWelcomeBody, style: theme.textTheme.bodyMedium?.copyWith(color: onColor)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Why there are no distances, with the way to fix it.
class _LocationHint extends ConsumerWidget {
  const _LocationHint({required this.problem});

  final LocationProblem problem;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final (text, action, onPressed) = switch (problem) {
      LocationProblem.serviceOff => (l10n.locationOff, l10n.locationSettings, () => Geolocator.openLocationSettings()),
      LocationProblem.deniedForever => (l10n.locationDenied, l10n.locationSettings, () => Geolocator.openAppSettings()),
      LocationProblem.denied => (l10n.locationDenied, l10n.locationAllow, () async => ref.invalidate(myLocationProvider)),
      LocationProblem.unavailable => (l10n.locationUnavailable, l10n.retry, () async => ref.invalidate(myLocationProvider)),
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
      child: Row(children: [
        Icon(Icons.near_me_disabled_outlined, size: 18, color: Theme.of(context).colorScheme.onSurfaceVariant),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: Theme.of(context).textTheme.bodySmall)),
        TextButton(
          onPressed: () async {
            await onPressed();
            ref.invalidate(myLocationProvider);
          },
          child: Text(action),
        ),
      ]),
    );
  }
}
