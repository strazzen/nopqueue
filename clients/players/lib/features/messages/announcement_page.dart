import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config.dart';
import '../../core/assets.dart';
import '../../core/html_colors.dart';
import '../../data/messaging.dart';
import '../../l10n/app_localizations.dart';
import '../../state.dart';
import '../../widgets/common.dart';

/// One announcement of a club: cover, title, formatted text (the dashboard editor's HTML, rendered as
/// native widgets) and the optional button, which opens its link outside the app.
class AnnouncementPage extends ConsumerStatefulWidget {
  const AnnouncementPage({super.key, required this.announcementId});

  final String announcementId;

  @override
  ConsumerState<AnnouncementPage> createState() => _AnnouncementPageState();
}

class _AnnouncementPageState extends ConsumerState<AnnouncementPage> {
  bool _reloaded = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final list = ref.watch(announcementsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.announcement)),
      body: list.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(announcementsProvider)),
        data: (items) {
          final a = items.where((x) => x.id == widget.announcementId).firstOrNull;
          if (a == null) {
            // Opened from a push before the list knew it (or the list is old): reload once.
            if (!_reloaded) {
              _reloaded = true;
              WidgetsBinding.instance.addPostFrameCallback((_) => ref.invalidate(announcementsProvider));
              return const LoadingView();
            }
            return EmptyView(icon: Icons.campaign_outlined, title: l10n.announcementGone, body: l10n.announcementGoneBody);
          }
          return _AnnouncementView(announcement: a);
        },
      ),
    );
  }
}

class _AnnouncementView extends StatelessWidget {
  const _AnnouncementView({required this.announcement});

  final Announcement announcement;

  Future<bool> _open(BuildContext context, String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).linkOpenFailed)));
      }
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final a = announcement;
    final cover = assetUrl(a.coverImageUrl);
    final html = a.bodyHtml;
    return ListView(
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        if (cover != null)
          AspectRatio(
            aspectRatio: 16 / 9,
            child: Image.network(cover, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox.shrink()),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(a.clubName.toUpperCase(),
                style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.primary, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(a.title, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(
              [
                formatDate(context, a.publishedAt),
                if (a.editedAt != null) l10n.announcementEdited,
                if (a.membersOnly) l10n.membersOnly,
              ].join(' · '),
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            if (html != null && html.isNotEmpty)
              HtmlWidget(
                adaptHtmlColors(html, theme.scaffoldBackgroundColor),
                baseUrl: Uri.parse(AppConfig.apiBaseUrl),
                textStyle: theme.textTheme.bodyLarge,
                onTapUrl: (url) => _open(context, url),
                customStylesBuilder: (element) => switch (element.localName) {
                  'blockquote' => {
                      'border-left': '3px solid #${theme.colorScheme.primary.toARGB32().toRadixString(16).substring(2)}',
                      'padding-left': '12px',
                      'margin': '8px 0',
                    },
                  'img' => {'border-radius': '10px'},
                  _ => null,
                },
                onErrorBuilder: (context, element, error) => const SizedBox.shrink(),
              )
            else
              Text(a.body, style: theme.textTheme.bodyLarge),
            if (a.hasButton) ...[
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => _open(context, a.actionUrl!),
                  icon: const Icon(Icons.open_in_new),
                  label: Text(a.actionLabel!),
                ),
              ),
            ],
          ]),
        ),
      ],
    );
  }
}
