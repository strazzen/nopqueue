import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../l10n/app_localizations.dart';
import '../../state.dart';
import '../../widgets/common.dart';
import 'auth_scaffold.dart';

/// The reset email carries a link `…/reset-password?token=…&email=…&tenant=players`. Until the app
/// opens such links by itself (app links), the player pastes it here.
class ResetPasswordPage extends ConsumerStatefulWidget {
  const ResetPasswordPage({super.key});

  @override
  ConsumerState<ResetPasswordPage> createState() => _ResetPasswordPageState();
}

class _ResetPasswordPageState extends ConsumerState<ResetPasswordPage> {
  /// Both password fields are hidden until the eye is tapped.
  bool _obscure = true;
  final _form = GlobalKey<FormState>();
  final _link = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _link.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  /// (email, token) from the pasted link, or null when it is not a reset link.
  static (String, String)? _parse(String text) {
    final uri = Uri.tryParse(text.trim());
    final email = uri?.queryParameters['email'];
    final token = uri?.queryParameters['token'];
    if (email == null || email.isEmpty || token == null || token.isEmpty) return null;
    return (email, token);
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final (email, token) = _parse(_link.text)!;
    setState(() => _busy = true);
    try {
      await ref.read(identityApiProvider).resetPassword(email: email, token: token, password: _password.text);
      if (!mounted) return;
      showMessage(context, AppLocalizations.of(context).passwordChanged);
      context.go('/login');
    } catch (e) {
      if (mounted) showMessage(context, errorMessage(context, e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AuthScaffold(
      title: l10n.resetTitle,
      subtitle: l10n.resetBody,
      showBack: true,
      children: [
        Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _link,
                decoration: InputDecoration(labelText: l10n.resetLink, prefixIcon: const Icon(Icons.link)),
                keyboardType: TextInputType.url,
                minLines: 1,
                maxLines: 3,
                validator: (v) => _parse(v ?? '') == null ? l10n.resetLinkInvalid : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _password,
                decoration: InputDecoration(
                  labelText: l10n.newPassword,
                  helperText: l10n.passwordRules,
                  helperMaxLines: 2,
                  suffixIcon: IconButton(
                    icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
                obscureText: _obscure,
                autofillHints: const [AutofillHints.newPassword],
                validator: (v) => Validators.newPassword(l10n, v),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _confirm,
                decoration: InputDecoration(labelText: l10n.confirmPassword),
                obscureText: _obscure,
                onFieldSubmitted: (_) => _submit(),
                validator: (v) => v == _password.text ? null : l10n.passwordsDontMatch,
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
              : Text(l10n.setPassword),
        ),
      ],
    );
  }
}
