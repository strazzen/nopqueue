import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/links.dart';
import '../../l10n/app_localizations.dart';
import '../../state.dart';
import '../../widgets/common.dart';
import 'auth_scaffold.dart';

class RegisterPage extends ConsumerStatefulWidget {
  const RegisterPage({super.key});

  @override
  ConsumerState<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends ConsumerState<RegisterPage> {
  /// Both password fields are hidden until the eye is tapped.
  bool _obscure = true;
  final _form = GlobalKey<FormState>();
  final _firstName = TextEditingController();
  final _lastName = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  String? _registeredEmail;

  @override
  void dispose() {
    for (final c in [_firstName, _lastName, _email, _phone, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final email = _email.text.trim();
      await ref.read(identityApiProvider).register(
            firstName: _firstName.text.trim(),
            lastName: _lastName.text.trim(),
            email: email,
            phone: _phone.text.trim(),
            password: _password.text,
          );
      if (mounted) setState(() => _registeredEmail = email);
    } catch (e) {
      if (mounted) showMessage(context, errorMessage(context, e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    if (_registeredEmail != null) {
      return AuthScaffold(
        title: l10n.registerDoneTitle,
        subtitle: l10n.registerDoneBody(_registeredEmail!),
        children: [
          const Icon(Icons.mark_email_read_outlined, size: 64),
          const SizedBox(height: 24),
          FilledButton(onPressed: () => context.go('/login'), child: Text(l10n.backToSignIn)),
        ],
      );
    }

    return AuthScaffold(
      title: l10n.registerTitle,
      showBack: true,
      children: [
        Form(
          key: _form,
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _firstName,
                  decoration: InputDecoration(labelText: l10n.firstName),
                  textCapitalization: TextCapitalization.words,
                  autofillHints: const [AutofillHints.givenName],
                  textInputAction: TextInputAction.next,
                  validator: (v) => Validators.required(l10n, v),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _lastName,
                  decoration: InputDecoration(labelText: l10n.lastName),
                  textCapitalization: TextCapitalization.words,
                  autofillHints: const [AutofillHints.familyName],
                  textInputAction: TextInputAction.next,
                  validator: (v) => Validators.required(l10n, v),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _email,
                  decoration: InputDecoration(labelText: l10n.email),
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  textInputAction: TextInputAction.next,
                  validator: (v) => Validators.email(l10n, v),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _phone,
                  decoration: InputDecoration(labelText: l10n.phone),
                  keyboardType: TextInputType.phone,
                  autofillHints: const [AutofillHints.telephoneNumber],
                  textInputAction: TextInputAction.next,
                  validator: (v) => Validators.required(l10n, v),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _password,
                  decoration: InputDecoration(
                    labelText: l10n.password,
                    helperText: l10n.passwordRules,
                    helperMaxLines: 2,
                    suffixIcon: IconButton(
                      icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                      onPressed: () => setState(() => _obscure = !_obscure),
                    ),
                  ),
                  obscureText: _obscure,
                  autofillHints: const [AutofillHints.newPassword],
                  textInputAction: TextInputAction.next,
                  validator: (v) => Validators.newPassword(l10n, v),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _confirm,
                  decoration: InputDecoration(labelText: l10n.confirmPassword),
                  obscureText: _obscure,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _submit(),
                  validator: (v) => v == _password.text ? null : l10n.passwordsDontMatch,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
              : Text(l10n.createAccount),
        ),
        TextButton(
          onPressed: () => launchUrl(privacyPolicyUrl, mode: LaunchMode.externalApplication),
          child: Text(l10n.registerPrivacyNotice, textAlign: TextAlign.center),
        ),
        const SizedBox(height: 16),
        Text(l10n.haveAccount, textAlign: TextAlign.center),
        TextButton(onPressed: () => context.go('/login'), child: Text(l10n.signIn)),
      ],
    );
  }
}
