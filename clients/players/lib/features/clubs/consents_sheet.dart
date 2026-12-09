import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';

/// What the player shares with a club besides name, nickname and phone.
class Consents {
  const Consents({required this.shareEmail, required this.shareCards});

  final bool shareEmail;
  final bool shareCards;
}

/// Bottom sheet to choose the consents before linking to [clubName] (or accepting its invitation).
/// Returns null when dismissed.
Future<Consents?> showConsentsSheet(BuildContext context, {required String clubName, required String confirmLabel}) {
  return showModalBottomSheet<Consents>(
    context: context,
    useRootNavigator: true, // above the tab bar, so the sheet rises with the keyboard
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => _ConsentsSheet(clubName: clubName, confirmLabel: confirmLabel),
  );
}

class _ConsentsSheet extends StatefulWidget {
  const _ConsentsSheet({required this.clubName, required this.confirmLabel});

  final String clubName;
  final String confirmLabel;

  @override
  State<_ConsentsSheet> createState() => _ConsentsSheetState();
}

class _ConsentsSheetState extends State<_ConsentsSheet> {
  bool _shareEmail = false;
  bool _shareCards = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.joinTitle(widget.clubName), style: text.titleLarge),
            const SizedBox(height: 8),
            Text(l10n.alwaysShared, style: text.bodyMedium),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.shareEmail),
              value: _shareEmail,
              onChanged: (v) => setState(() => _shareEmail = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.shareCards),
              value: _shareCards,
              onChanged: (v) => setState(() => _shareCards = v),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => Navigator.pop(context, Consents(shareEmail: _shareEmail, shareCards: _shareCards)),
              child: Text(widget.confirmLabel),
            ),
          ],
        ),
      ),
    );
  }
}
