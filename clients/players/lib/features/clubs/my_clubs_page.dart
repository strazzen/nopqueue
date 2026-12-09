import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/models.dart';
import '../../l10n/app_localizations.dart';
import '../../state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import 'consents_sheet.dart';

class MyClubsPage extends ConsumerWidget {
  const MyClubsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final clubs = ref.watch(myClubsProvider);
    final invitations = ref.watch(invitationsProvider).value ?? const <MyInvitation>[];

    Future<void> refresh() async {
      refreshClubs(ref);
      await ref.read(myClubsProvider.future);
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.myClubsTitle)),
      body: clubs.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(error: e, onRetry: () => refreshClubs(ref)),
        data: (list) => RefreshIndicator(
          onRefresh: refresh,
          child: list.isEmpty && invitations.isEmpty
              ? ListView(children: [
                  SizedBox(
                    height: MediaQuery.sizeOf(context).height * 0.6,
                    child: EmptyView(
                      icon: Icons.sports_tennis,
                      title: l10n.noClubsTitle,
                      body: l10n.noClubsBody,
                      action: FilledButton.icon(
                        onPressed: () => context.go('/find'),
                        icon: const Icon(Icons.search),
                        label: Text(l10n.findClubs),
                      ),
                    ),
                  ),
                ])
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (invitations.isNotEmpty) ...[
                      Text(l10n.invitationsTitle, style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 8),
                      for (final invitation in invitations) _InvitationCard(invitation: invitation),
                      const SizedBox(height: 16),
                    ],
                    for (final club in list) _ClubTile(club: club),
                  ],
                ),
        ),
      ),
    );
  }
}

class _ClubTile extends StatelessWidget {
  const _ClubTile({required this.club});

  final MyClub club;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final subtitle = !club.isActive
        ? l10n.revoked
        : [
            club.isMember ? l10n.member : l10n.notMember,
            if (club.clubLevel != null) '${l10n.clubLevel} ${club.clubLevel!.toStringAsFixed(1)}',
          ].join(' · ');

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading: CircleAvatar(
          backgroundColor: club.isActive ? NopQueueColors.blue : scheme.surfaceContainerHighest,
          foregroundColor: club.isActive ? Colors.white : scheme.onSurfaceVariant,
          child: Text(club.clubName.characters.first.toUpperCase()),
        ),
        title: Text(club.clubName, style: TextStyle(color: club.isActive ? null : scheme.onSurfaceVariant)),
        subtitle: Text(subtitle),
        trailing: club.isMember ? const Icon(Icons.verified, color: NopQueueColors.teal) : const Icon(Icons.chevron_right),
        onTap: () => context.go('/clubs/${Uri.encodeComponent(club.clubId)}'),
      ),
    );
  }
}

class _InvitationCard extends ConsumerStatefulWidget {
  const _InvitationCard({required this.invitation});

  final MyInvitation invitation;

  @override
  ConsumerState<_InvitationCard> createState() => _InvitationCardState();
}

class _InvitationCardState extends ConsumerState<_InvitationCard> {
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final invitation = widget.invitation;
    final api = ref.read(membersApiProvider);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      color: Theme.of(context).colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              const Icon(Icons.mail_outline),
              const SizedBox(width: 12),
              Expanded(child: Text(l10n.invitationFrom(invitation.clubName))),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _busy ? null : () => _run(() => api.declineInvitation(invitation.invitationId), l10n.declined),
                  child: Text(l10n.decline),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: _busy
                      ? null
                      : () async {
                          final consents = await showConsentsSheet(context, clubName: invitation.clubName, confirmLabel: l10n.accept);
                          if (consents == null) return;
                          await _run(
                            () => api.acceptInvitation(invitation.invitationId,
                                shareEmail: consents.shareEmail, shareCards: consents.shareCards),
                            l10n.joined(invitation.clubName),
                          );
                        },
                  child: Text(l10n.accept),
                ),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}
