import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../state.dart';
import '../../widgets/common.dart';

/// The opinions other players gave me, with who gave them, newest first.
class ReceivedRatingsPage extends ConsumerWidget {
  const ReceivedRatingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final ratings = ref.watch(receivedRatingsProvider);
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.receivedOpinions)),
      body: ratings.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(receivedRatingsProvider)),
        data: (list) => list.isEmpty
            ? EmptyView(icon: Icons.groups_outlined, title: l10n.noPeerOpinions, body: l10n.noReceivedOpinionsBody)
            : RefreshIndicator(
                onRefresh: () => ref.refresh(receivedRatingsProvider.future),
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, i) {
                    final r = list[i];
                    return ListTile(
                      leading: CircleAvatar(child: Text(r.level.toStringAsFixed(1))),
                      title: Text(r.raterName),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${levelName(l10n, r.level)} · ${formatDate(context, r.updatedAtUtc)}', style: text.bodySmall),
                          if (r.comment != null) ...[
                            const SizedBox(height: 4),
                            Text(r.comment!),
                          ],
                        ],
                      ),
                    );
                  },
                ),
              ),
      ),
    );
  }
}
