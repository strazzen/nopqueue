import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/links.dart';
import '../../data/models.dart';
import '../../data/push_api.dart';
import '../../l10n/app_localizations.dart';
import '../../state.dart';
import '../../widgets/common.dart';

class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final profile = ref.watch(profileProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.profileTitle),
        actions: [
          IconButton(
            tooltip: l10n.editProfile,
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => context.go('/profile/edit'),
          ),
        ],
      ),
      body: profile.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(profileProvider)),
        data: (p) => p == null
            ? const LoadingView()
            : RefreshIndicator(
                onRefresh: () => ref.refresh(profileProvider.future),
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    _Header(profile: p),
                    const SizedBox(height: 16),
                    _LevelCard(profile: p),
                    const SizedBox(height: 16),
                    const _MatchesCard(),
                    const SizedBox(height: 16),
                    const _DocumentsCard(),
                    const SizedBox(height: 16),
                    _CardsCard(profile: p),
                    const SizedBox(height: 16),
                    const _NotificationsCard(),
                    const SizedBox(height: 16),
                    const _SettingsCard(),
                  ],
                ),
              ),
      ),
    );
  }
}

class _Header extends ConsumerStatefulWidget {
  const _Header({required this.profile});

  final PlayerProfile profile;

  @override
  ConsumerState<_Header> createState() => _HeaderState();
}

class _HeaderState extends ConsumerState<_Header> {
  bool _busy = false;

  Future<void> _changePhoto() async {
    final l10n = AppLocalizations.of(context);
    final hasPhoto = widget.profile.photoUrl != null;
    final choice = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(title: Text(l10n.changePhoto), subtitle: Text(l10n.photoHint)),
          ListTile(leading: const Icon(Icons.photo_library_outlined), title: Text(l10n.photoFromGallery), onTap: () => Navigator.pop(context, 'gallery')),
          ListTile(leading: const Icon(Icons.photo_camera_outlined), title: Text(l10n.photoFromCamera), onTap: () => Navigator.pop(context, 'camera')),
          if (hasPhoto)
            ListTile(leading: const Icon(Icons.delete_outline), title: Text(l10n.removePhoto), onTap: () => Navigator.pop(context, 'remove')),
        ]),
      ),
    );
    if (choice == null || !mounted) return;

    setState(() => _busy = true);
    try {
      final api = ref.read(membersApiProvider);
      if (choice == 'remove') {
        await api.removeMyPhoto();
        if (mounted) showMessage(context, l10n.photoRemoved);
      } else {
        final picked = await ImagePicker().pickImage(
          source: choice == 'camera' ? ImageSource.camera : ImageSource.gallery,
          maxWidth: 1024,
          maxHeight: 1024,
          imageQuality: 85,
        );
        if (picked == null) return;
        final bytes = await picked.readAsBytes();
        final name = picked.name.toLowerCase().endsWith('.png') ? picked.name : '${picked.name.split('.').first}.jpg';
        await api.uploadMyPhoto(bytes, name, name.endsWith('.png') ? 'image/png' : 'image/jpeg');
        if (mounted) showMessage(context, l10n.photoSaved);
      }
      ref.invalidate(profileProvider);
    } catch (e) {
      if (mounted) showMessage(context, errorMessage(context, e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = widget.profile;
    final text = Theme.of(context).textTheme;
    return Row(
      children: [
        InkWell(
          customBorder: const CircleBorder(),
          onTap: _busy ? null : _changePhoto,
          child: Stack(children: [
            PlayerAvatar(name: profile.fullName, photoUrl: profile.photoUrl, radius: 32),
            Positioned(
              right: 0,
              bottom: 0,
              child: CircleAvatar(
                radius: 11,
                backgroundColor: Theme.of(context).colorScheme.surface,
                child: _busy
                    ? const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.photo_camera, size: 14),
              ),
            ),
          ]),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(profile.fullName, style: text.titleLarge),
              if (profile.nickname != null) Text('“${profile.nickname}”', style: text.bodyMedium),
              const SizedBox(height: 4),
              Text(profile.phone, style: text.bodySmall),
              if (profile.contactEmail != null) Text(profile.contactEmail!, style: text.bodySmall),
            ],
          ),
        ),
      ],
    );
  }
}

class _LevelCard extends StatelessWidget {
  const _LevelCard({required this.profile});

  final PlayerProfile profile;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final peer = profile.peerLevel;
    return Card(
      child: Column(
        children: [
          ListTile(
            leading: const Icon(Icons.trending_up),
            title: Text(l10n.declaredLevel),
            subtitle: Text(levelText(l10n, profile.selfLevel)),
          ),
          ListTile(
            leading: const Icon(Icons.swap_horiz),
            title: Text(l10n.playingSide),
            subtitle: Text(switch (profile.side) {
              PlayingSide.right => l10n.sideRight,
              PlayingSide.left => l10n.sideLeft,
              PlayingSide.both => l10n.sideBoth,
              PlayingSide.unspecified => l10n.sideUnspecified,
            }),
          ),
          ListTile(
            leading: const Icon(Icons.groups_outlined),
            title: Text(peer.average == null
                ? l10n.noPeerOpinions
                : l10n.peerLevel(peer.average!.toStringAsFixed(1), peer.count)),
            subtitle: peer.count > 0 ? Text(l10n.seeWhoRated) : null,
            trailing: peer.count > 0 ? const Icon(Icons.chevron_right) : null,
            onTap: peer.count > 0 ? () => context.go('/profile/ratings') : null,
          ),
        ],
      ),
    );
  }
}

/// Matches with a confirmed result: played, won, lost; opens the played matches.
class _MatchesCard extends ConsumerWidget {
  const _MatchesCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final stats = ref.watch(myMatchStatsProvider).value;
    return Card(
      child: ListTile(
        leading: const Icon(Icons.emoji_events_outlined),
        title: Text(l10n.playedMatchesTitle),
        subtitle: Text(stats == null
            ? '…'
            : stats.played == 0
                ? l10n.noResultsYet
                : '${l10n.matchStats(stats.played, stats.won, stats.lost)} · ${l10n.winRate(stats.winPercent!.round())}'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.go('/profile/matches'),
      ),
    );
  }
}

/// My documents; red when a club I am linked to is missing a required one.
class _DocumentsCard extends ConsumerWidget {
  const _DocumentsCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final blocked = (ref.watch(myClubDocumentsProvider).value ?? const []).where((c) => c.isBlocked).toList();
    final count = ref.watch(myDocumentsProvider).value?.length;
    return Card(
      child: ListTile(
        leading: Icon(Icons.folder_shared_outlined, color: blocked.isEmpty ? null : scheme.error),
        title: Text(l10n.myDocuments),
        subtitle: blocked.isNotEmpty
            ? Text(l10n.documentsMissingFor(blocked.map((c) => c.clubName).join(', ')), style: TextStyle(color: scheme.error))
            : Text(count == null || count == 0 ? l10n.myDocumentsHint : l10n.documentsCount(count)),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.go('/profile/documents'),
      ),
    );
  }
}

class _CardsCard extends StatelessWidget {
  const _CardsCard({required this.profile});

  final PlayerProfile profile;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            leading: const Icon(Icons.badge_outlined),
            title: Text(l10n.federationCards),
            subtitle: Text(l10n.federationCardsHint),
          ),
          if (profile.federationCards.isEmpty)
            Padding(padding: const EdgeInsets.fromLTRB(72, 0, 16, 16), child: Text(l10n.noCards))
          else
            for (final card in profile.federationCards)
              ListTile(
                contentPadding: const EdgeInsets.fromLTRB(72, 0, 16, 0),
                title: Text('${card.federation} · ${card.number}'),
                subtitle: card.validUntil == null ? null : Text('${l10n.validUntil} ${formatDate(context, card.validUntil!)}'),
              ),
        ],
      ),
    );
  }
}

/// Which pushes the player wants; each switch is saved at once.
class _NotificationsCard extends ConsumerWidget {
  const _NotificationsCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final prefs = ref.watch(pushPreferencesProvider);

    Future<void> save(PushPreferences next) async {
      try {
        await ref.read(pushApiProvider).updatePreferences(next);
        ref.invalidate(pushPreferencesProvider);
      } catch (e) {
        if (context.mounted) showMessage(context, errorMessage(context, e), error: true);
      }
    }

    return Card(
      child: prefs.when(
        loading: () => const Padding(padding: EdgeInsets.all(24), child: LoadingView()),
        error: (e, _) => ListTile(
          leading: const Icon(Icons.notifications_off_outlined),
          title: Text(l10n.notifications),
          subtitle: Text(errorMessage(context, e)),
        ),
        data: (p) => Column(children: [
          ListTile(leading: const Icon(Icons.notifications_outlined), title: Text(l10n.notifications), subtitle: Text(l10n.notificationsHint)),
          SwitchListTile(title: Text(l10n.notifyMessages), value: p.messages, onChanged: (v) => save(p.copyWith(messages: v))),
          SwitchListTile(title: Text(l10n.notifyAnnouncements), value: p.announcements, onChanged: (v) => save(p.copyWith(announcements: v))),
          SwitchListTile(title: Text(l10n.notifyMatches), subtitle: Text(l10n.notifyMatchesHint), value: p.matches, onChanged: (v) => save(p.copyWith(matches: v))),
          SwitchListTile(title: Text(l10n.notifyReminders), subtitle: Text(l10n.notifyRemindersHint), value: p.reminders, onChanged: (v) => save(p.copyWith(reminders: v))),
          SwitchListTile(title: Text(l10n.notifyDocuments), subtitle: Text(l10n.notifyDocumentsHint), value: p.documents, onChanged: (v) => save(p.copyWith(documents: v))),
        ]),
      ),
    );
  }
}

class _SettingsCard extends ConsumerWidget {
  const _SettingsCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final current = ref.watch(localeProvider)?.languageCode ?? Localizations.localeOf(context).languageCode;
    return Card(
      child: Column(
        children: [
          ListTile(
            leading: const Icon(Icons.language),
            title: Text(l10n.language),
            trailing: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'it', label: Text('IT')),
                ButtonSegment(value: 'en', label: Text('EN')),
              ],
              selected: {current},
              onSelectionChanged: (value) => ref.read(localeProvider.notifier).set(Locale(value.first)),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.logout),
            title: Text(l10n.signOut),
            onTap: () async {
              final confirmed = await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  title: Text(l10n.signOutConfirm),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.cancel)),
                    FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(l10n.signOut)),
                  ],
                ),
              );
              if (confirmed == true) await ref.read(authProvider.notifier).signOut();
            },
          ),
          ListTile(
            leading: const Icon(Icons.privacy_tip_outlined),
            title: Text(l10n.privacyPolicy),
            onTap: () => launchUrl(privacyPolicyUrl, mode: LaunchMode.externalApplication),
          ),
          ListTile(
            leading: Icon(Icons.delete_forever_outlined, color: Theme.of(context).colorScheme.error),
            title: Text(l10n.deleteAccount, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            onTap: () => context.go('/profile/delete'),
          ),
        ],
      ),
    );
  }
}
