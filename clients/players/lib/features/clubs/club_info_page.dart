import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/assets.dart';
import '../../core/location.dart';
import '../../data/booking_models.dart';
import '../../data/models.dart';
import '../../l10n/app_localizations.dart';
import '../../state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import 'consents_sheet.dart';

/// A club's page for every player, linked or not: gallery, description, where it is (Google Maps),
/// contacts and its numbers of the last 30 days (no money).
class ClubInfoPage extends ConsumerStatefulWidget {
  const ClubInfoPage({super.key, required this.clubId});

  final String clubId;

  @override
  ConsumerState<ClubInfoPage> createState() => _ClubInfoPageState();
}

class _ClubInfoPageState extends ConsumerState<ClubInfoPage> {
  bool _joining = false;

  Future<void> _open(Uri uri) async {
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) && mounted) {
      showMessage(context, uri.toString(), error: true);
    }
  }

  Future<void> _join(ClubCard club) async {
    final l10n = AppLocalizations.of(context);
    final consents = await showConsentsSheet(context, clubName: club.name, confirmLabel: l10n.linkToClub);
    if (consents == null) return;
    setState(() => _joining = true);
    try {
      await ref.read(membersApiProvider).joinClub(club.clubId, shareEmail: consents.shareEmail, shareCards: consents.shareCards);
      refreshClubs(ref);
      ref.invalidate(clubCardProvider(club.clubId));
      if (mounted) showMessage(context, l10n.joined(club.name));
    } catch (e) {
      if (mounted) showMessage(context, errorMessage(context, e), error: true);
    } finally {
      if (mounted) setState(() => _joining = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final card = ref.watch(clubCardProvider(widget.clubId));
    return card.when(
      loading: () => Scaffold(appBar: AppBar(), body: const LoadingView()),
      error: (e, _) => Scaffold(
        appBar: AppBar(),
        body: ErrorView(error: e, onRetry: () => ref.invalidate(clubCardProvider(widget.clubId))),
      ),
      data: (club) => _page(context, club),
    );
  }

  Widget _page(BuildContext context, ClubCard club) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final cover = club.media.where((m) => m.isCover).firstOrNull;
    final empty = club.description == null && club.address == null && club.media.isEmpty;

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () {
          ref.invalidate(clubActivityProvider(club.clubId));
          return ref.refresh(clubCardProvider(club.clubId).future);
        },
        child: CustomScrollView(
          slivers: [
            SliverAppBar(
              pinned: true,
              expandedHeight: cover == null ? null : 220,
              title: Text(club.name),
              flexibleSpace: cover == null
                  ? null
                  : FlexibleSpaceBar(
                      background: Image.network(assetUrl(cover.url)!, fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const ColoredBox(color: NopQueueColors.teal)),
                    ),
            ),
            SliverPadding(
              padding: const EdgeInsets.all(16),
              sliver: SliverList.list(
                children: [
                  if (club.city != null) Text(club.city!, style: text.titleMedium),
                  if (empty) ...[
                    const SizedBox(height: 8),
                    Text(l10n.noClubInfo, style: text.bodyMedium),
                  ],
                  if (club.description != null) ...[
                    const SizedBox(height: 8),
                    Text(club.description!, style: text.bodyLarge),
                  ],
                  if (!club.isLinked) ...[
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _joining ? null : () => _join(club),
                      icon: const Icon(Icons.link),
                      label: Text(l10n.linkToClub),
                    ),
                  ],
                  if (club.media.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    Text(l10n.gallery, style: text.titleMedium),
                    const SizedBox(height: 8),
                    _Gallery(club: club, onOpen: _open),
                  ],
                  const SizedBox(height: 20),
                  _WhereCard(club: club, onOpen: _open),
                  const SizedBox(height: 16),
                  _NumbersCard(club: club),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Gallery extends StatelessWidget {
  const _Gallery({required this.club, required this.onOpen});

  final ClubCard club;
  final Future<void> Function(Uri) onOpen;

  @override
  Widget build(BuildContext context) {
    final photos = club.photos;
    return SizedBox(
      height: 132,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: club.media.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final m = club.media[i];
          return InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => m.kind == ClubMediaKind.photo
                ? Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => _PhotoViewer(photos: photos, initial: photos.indexOf(m)),
                    fullscreenDialog: true,
                  ))
                : onOpen(Uri.parse(assetUrl(m.url)!)),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(width: 176, child: _Thumb(media: m)),
            ),
          );
        },
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.media});

  final ClubMedia media;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (media.kind == ClubMediaKind.photo) {
      return Stack(fit: StackFit.expand, children: [
        Image.network(assetUrl(media.url)!, fit: BoxFit.cover, errorBuilder: (_, _, _) => const ColoredBox(color: Colors.black12)),
        if (media.caption != null) _Caption(media.caption!),
      ]);
    }
    final youTube = RegExp(r'(?:youtu\.be/|[?&]v=|/shorts/)([\w-]{6,})').firstMatch(media.url)?.group(1);
    return Stack(fit: StackFit.expand, children: [
      if (youTube != null)
        Image.network('https://img.youtube.com/vi/$youTube/hqdefault.jpg', fit: BoxFit.cover,
            errorBuilder: (_, _, _) => const ColoredBox(color: Colors.black87))
      else
        const ColoredBox(color: Colors.black87),
      Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.play_circle_fill, color: Colors.white, size: 44),
          Text(l10n.watchVideo, style: const TextStyle(color: Colors.white)),
        ]),
      ),
      if (media.caption != null) _Caption(media.caption!),
    ]);
  }
}

class _Caption extends StatelessWidget {
  const _Caption(this.caption);

  final String caption;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.bottomLeft,
        child: Container(
          width: double.infinity,
          color: Colors.black54,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Text(caption, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 12)),
        ),
      );
}

/// The club's photos full screen, swiping between them.
class _PhotoViewer extends StatelessWidget {
  const _PhotoViewer({required this.photos, required this.initial});

  final List<ClubMedia> photos;
  final int initial;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
      body: PageView.builder(
        controller: PageController(initialPage: initial < 0 ? 0 : initial),
        itemCount: photos.length,
        itemBuilder: (context, i) => Column(
          children: [
            Expanded(child: InteractiveViewer(child: Center(child: Image.network(assetUrl(photos[i].url)!)))),
            if (photos[i].caption != null)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(photos[i].caption!, style: const TextStyle(color: Colors.white)),
              ),
          ],
        ),
      ),
    );
  }
}

class _WhereCard extends ConsumerWidget {
  const _WhereCard({required this.club, required this.onOpen});

  final ClubCard club;
  final Future<void> Function(Uri) onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final here = club.hasPosition ? ref.watch(myLocationProvider).value?.point : null;
    final km = here == null ? null : distanceKm(here, GeoPoint(club.latitude!, club.longitude!));
    final address = [club.address, club.city, club.countryName].whereType<String>().join(', ');
    final website = club.website == null ? null : Uri.tryParse(club.website!);
    if (address.isEmpty && !club.hasPosition && club.phone == null && website == null) return const SizedBox.shrink();

    return Card(
      child: Column(children: [
        if (address.isNotEmpty || club.hasPosition)
          ListTile(
            leading: const Icon(Icons.place_outlined),
            title: Text(address.isEmpty ? club.name : address),
            subtitle: club.hasPosition
                ? Text(km == null ? l10n.openInMaps : '${l10n.distanceFromYou(formatDistance(context, km))} · ${l10n.openInMaps}')
                : null,
            trailing: club.hasPosition ? const Icon(Icons.map_outlined) : null,
            onTap: club.hasPosition ? () => onOpen(googleMapsUri(club.latitude!, club.longitude!)) : null,
          ),
        if (club.phone != null)
          ListTile(
            leading: const Icon(Icons.phone_outlined),
            title: Text(club.phone!),
            subtitle: Text(l10n.callClub),
            onTap: () => onOpen(Uri(scheme: 'tel', path: club.phone!.replaceAll(' ', ''))),
          ),
        if (website != null)
          ListTile(
            leading: const Icon(Icons.language),
            title: Text(l10n.website),
            subtitle: Text(club.website!),
            onTap: () => onOpen(website),
          ),
      ]),
    );
  }
}

class _NumbersCard extends ConsumerWidget {
  const _NumbersCard({required this.club});

  final ClubCard club;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final activity = ref.watch(clubActivityProvider(club.clubId));
    final ClubActivity? a = activity.value;
    String decimal(double? v) => v == null ? '—' : v.toStringAsFixed(1);

    final stats = <(String, String)>[
      (l10n.statPlayers, '${club.linkedPlayers}'),
      (l10n.statMembers, '${club.members}'),
      (l10n.statMatches, a == null ? '…' : '${a.matches}'),
      (l10n.statOccupancy, a == null ? '…' : '${decimal(a.occupancyPercent)}%'),
      (l10n.statAveragePlayers, a == null ? '…' : decimal(a.averagePlayers)),
      (l10n.statDistinctPlayers, a == null ? '…' : '${a.distinctPlayers}'),
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l10n.clubNumbers, style: text.titleMedium),
          Text(l10n.last30Days, style: text.bodySmall),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 1.7,
            children: [
              for (final (label, value) in stats)
                Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text(value, style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700, color: NopQueueColors.teal)),
                  const SizedBox(height: 2),
                  Text(label, textAlign: TextAlign.center, style: text.bodySmall),
                ]),
            ],
          ),
        ]),
      ),
    );
  }
}
