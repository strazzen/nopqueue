import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/models.dart';
import '../../l10n/app_localizations.dart';
import '../../state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../messages/chat_page.dart';
import 'consents_sheet.dart';

/// One club I am (or was) linked to: my status there and what it can see.
class ClubDetailPage extends ConsumerStatefulWidget {
  const ClubDetailPage({super.key, required this.clubId});

  final String clubId;

  @override
  ConsumerState<ClubDetailPage> createState() => _ClubDetailPageState();
}

class _ClubDetailPageState extends ConsumerState<ClubDetailPage> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() => _busy = true);
    try {
      await action();
      refreshClubs(ref);
      if (mounted) showMessage(context, done);
    } catch (e) {
      if (mounted) showMessage(context, errorMessage(context, e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _leave(MyClub club) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.leaveTitle(club.clubName)),
        content: Text(l10n.leaveBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.cancel)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(l10n.leave)),
        ],
      ),
    );
    if (confirmed != true) return;
    await _run(() => ref.read(membersApiProvider).leaveClub(club.clubId), l10n.left(club.clubName));
  }

  Future<void> _rejoin(MyClub club) async {
    final l10n = AppLocalizations.of(context);
    final consents = await showConsentsSheet(context, clubName: club.clubName, confirmLabel: l10n.rejoin);
    if (consents == null) return;
    await _run(
      () => ref.read(membersApiProvider).joinClub(club.clubId, shareEmail: consents.shareEmail, shareCards: consents.shareCards),
      l10n.joined(club.clubName),
    );
  }

  Future<void> _setConsents(MyClub club, {bool? shareEmail, bool? shareCards}) => _run(
        () => ref.read(membersApiProvider).updateConsents(
              club.clubId,
              shareEmail: shareEmail ?? club.shareEmail,
              shareCards: shareCards ?? club.shareFederationCards,
            ),
        AppLocalizations.of(context).consentsSaved,
      );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final clubs = ref.watch(myClubsProvider);

    return clubs.when(
      loading: () => Scaffold(appBar: AppBar(), body: const LoadingView()),
      error: (e, _) => Scaffold(appBar: AppBar(), body: ErrorView(error: e, onRetry: () => refreshClubs(ref))),
      data: (list) {
        final club = list.where((c) => c.clubId == widget.clubId).firstOrNull;
        // Right after linking, the list is still refreshing: wait for it before giving up.
        if (club == null && clubs.isLoading) {
          return Scaffold(appBar: AppBar(), body: const LoadingView());
        }
        if (club == null) {
          // Not linked (e.g. the link list changed): back to the list.
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) context.go('/clubs');
          });
          return Scaffold(appBar: AppBar(), body: const LoadingView());
        }
        return Scaffold(
          appBar: AppBar(title: Text(club.clubName)),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _StatusCard(club: club),
              const SizedBox(height: 16),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.storefront_outlined),
                  title: Text(l10n.clubInfo),
                  subtitle: Text(l10n.clubInfoHint),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/club/${Uri.encodeComponent(club.clubId)}'),
                ),
              ),
              if (club.isActive) ...[
                const SizedBox(height: 8),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.chat_bubble_outline),
                    title: Text(l10n.writeToClub),
                    subtitle: Text(l10n.writeToClubHint),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => openConversation(context, ref, (api) => api.startClub(club.clubId)),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              if (club.isActive) ...[
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.groups_outlined),
                    title: Text(l10n.clubPlayers),
                    subtitle: Text(l10n.clubPlayersHint),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.go(
                      '/clubs/${Uri.encodeComponent(club.clubId)}/players?name=${Uri.encodeQueryComponent(club.clubName)}',
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ListTile(
                        leading: const Icon(Icons.visibility_outlined),
                        title: Text(l10n.whatClubSees),
                        subtitle: Text(l10n.alwaysShared),
                      ),
                      SwitchListTile(
                        title: Text(l10n.shareEmail),
                        value: club.shareEmail,
                        onChanged: _busy ? null : (v) => _setConsents(club, shareEmail: v),
                      ),
                      SwitchListTile(
                        title: Text(l10n.shareCards),
                        value: club.shareFederationCards,
                        onChanged: _busy ? null : (v) => _setConsents(club, shareCards: v),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                OutlinedButton.icon(
                  onPressed: _busy ? null : () => _leave(club),
                  icon: const Icon(Icons.link_off),
                  label: Text(l10n.leave),
                  style: OutlinedButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
                ),
              ] else
                FilledButton.icon(
                  onPressed: _busy ? null : () => _rejoin(club),
                  icon: const Icon(Icons.link),
                  label: Text(l10n.rejoin),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.club});

  final MyClub club;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final until = club.membershipValidUntil;
    final String membership;
    if (club.isMember) {
      membership = l10n.memberUntil(club.membershipType ?? l10n.member, formatDate(context, until!));
    } else if (club.membershipType != null && until != null) {
      membership = l10n.membershipExpired(formatDate(context, until));
    } else {
      membership = l10n.notMember;
    }

    return Card(
      child: Column(
        children: [
          ListTile(
            leading: Icon(club.isActive ? Icons.link : Icons.link_off, color: club.isActive ? NopQueueColors.teal : null),
            title: Text(club.isActive ? l10n.linked : l10n.revoked),
            subtitle: club.isActive ? Text(l10n.linkedSince(formatDate(context, club.linkedAtUtc))) : null,
          ),
          ListTile(
            leading: Icon(club.isMember ? Icons.verified : Icons.card_membership_outlined,
                color: club.isMember ? NopQueueColors.teal : null),
            title: Text(l10n.membership),
            subtitle: Text(membership),
          ),
          ListTile(
            leading: const Icon(Icons.trending_up),
            title: Text(l10n.clubLevel),
            subtitle: Text(levelText(l10n, club.clubLevel)),
          ),
        ],
      ),
    );
  }
}
