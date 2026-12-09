import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models.dart';
import '../../l10n/app_localizations.dart';
import '../../state.dart';
import '../../widgets/common.dart';
import '../play/booking_widgets.dart';

/// Deleting the account for good: what goes, what stays, confirmed with the password.
class DeleteAccountPage extends ConsumerStatefulWidget {
  const DeleteAccountPage({super.key});

  @override
  ConsumerState<DeleteAccountPage> createState() => _DeleteAccountPageState();
}

class _DeleteAccountPageState extends ConsumerState<DeleteAccountPage> {
  final _password = TextEditingController();
  bool _obscure = true;
  bool _busy = false;
  bool _wrongPassword = false;
  List<AccountDeletionBlock> _blocks = const [];

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.deleteAccountConfirm),
        content: Text(l10n.deleteAccountConfirmBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.cancel)),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.deleteAccount),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _busy = true;
      _wrongPassword = false;
      _blocks = const [];
    });
    try {
      final result = await ref.read(membersApiProvider).deleteMyAccount(_password.text);
      if (!mounted) return;
      if (result.deleted) {
        // The router goes back to the sign-in page.
        await ref.read(authProvider.notifier).accountDeleted();
        return;
      }
      setState(() {
        _busy = false;
        _wrongPassword = result.invalidCredentials;
        _blocks = result.blocks;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errorMessage(context, e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final error = Theme.of(context).colorScheme.error;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.deleteAccount)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(l10n.deleteAccountGoneTitle, style: text.titleMedium),
          const SizedBox(height: 4),
          Text(l10n.deleteAccountGone),
          const SizedBox(height: 16),
          Text(l10n.deleteAccountStaysTitle, style: text.titleMedium),
          const SizedBox(height: 4),
          Text(l10n.deleteAccountStays),
          const SizedBox(height: 24),
          if (_blocks.isNotEmpty) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l10n.deleteAccountBlocked, style: text.titleSmall),
                    const SizedBox(height: 8),
                    for (final block in _blocks)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          '${block.clubName} · ${shortDate(context, block.date)} ${block.start.substring(0, 5)}\n'
                          '${block.isOrganizer ? l10n.deleteAccountBlockOrganizer : l10n.deleteAccountBlockTooLate}',
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
          TextField(
            controller: _password,
            obscureText: _obscure,
            onChanged: (_) => setState(() => _wrongPassword = false),
            decoration: InputDecoration(
              labelText: l10n.password,
              errorText: _wrongPassword ? l10n.deleteAccountWrongPassword : null,
              suffixIcon: IconButton(
                icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: error),
            onPressed: _busy || _password.text.isEmpty ? null : _delete,
            child: _busy
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(l10n.deleteAccount),
          ),
        ],
      ),
    );
  }
}
