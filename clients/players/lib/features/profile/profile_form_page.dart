import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/models.dart';
import '../../l10n/app_localizations.dart';
import '../../state.dart';
import '../../widgets/common.dart';

/// Creates the profile (onboarding, right after the first sign-in) or edits it.
class ProfileFormPage extends ConsumerStatefulWidget {
  const ProfileFormPage({super.key, required this.onboarding});

  final bool onboarding;

  @override
  ConsumerState<ProfileFormPage> createState() => _ProfileFormPageState();
}

class _CardDraft {
  _CardDraft(this.federation, this.number, this.validUntil);

  final TextEditingController federation;
  final TextEditingController number;
  DateTime? validUntil;

  void dispose() {
    federation.dispose();
    number.dispose();
  }
}

class _ProfileFormPageState extends ConsumerState<ProfileFormPage> {
  final _form = GlobalKey<FormState>();
  final _firstName = TextEditingController();
  final _lastName = TextEditingController();
  final _nickname = TextEditingController();
  final _phone = TextEditingController();
  final _contactEmail = TextEditingController();
  double? _level;
  Gender? _gender;
  PlayingSide _side = PlayingSide.unspecified;
  final _cards = <_CardDraft>[];
  bool _busy = false;
  bool _filled = false;

  @override
  void initState() {
    super.initState();
    if (widget.onboarding) _prefillFromAccount();
  }

  /// Name and phone were given at registration: start from them.
  Future<void> _prefillFromAccount() async {
    try {
      final account = await ref.read(identityApiProvider).getAccount();
      if (!mounted) return;
      void set(TextEditingController c, Object? value) {
        if (c.text.isEmpty && value is String) c.text = value;
      }
      set(_firstName, account['firstName']);
      set(_lastName, account['lastName']);
      set(_phone, account['phoneNumber']);
    } catch (_) {
      // Prefilling is a convenience: the player types the fields otherwise.
    }
  }

  @override
  void dispose() {
    for (final c in [_firstName, _lastName, _nickname, _phone, _contactEmail]) {
      c.dispose();
    }
    for (final card in _cards) {
      card.dispose();
    }
    super.dispose();
  }

  void _fill(PlayerProfile? profile) {
    if (_filled || profile == null) return;
    _filled = true;
    _firstName.text = profile.firstName;
    _lastName.text = profile.lastName;
    _nickname.text = profile.nickname ?? '';
    _phone.text = profile.phone;
    _contactEmail.text = profile.contactEmail ?? '';
    _level = profile.selfLevel;
    _gender = profile.gender;
    _side = profile.side;
    for (final c in profile.federationCards) {
      _cards.add(_CardDraft(TextEditingController(text: c.federation), TextEditingController(text: c.number), c.validUntil));
    }
  }

  String? _optional(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final api = ref.read(membersApiProvider);
    try {
      await api.upsertMyProfile(ProfileInput(
        firstName: _firstName.text.trim(),
        lastName: _lastName.text.trim(),
        nickname: _optional(_nickname),
        phone: _phone.text.trim(),
        contactEmail: _optional(_contactEmail),
        selfLevel: _level,
        gender: _gender,
        side: _side,
      ));
      await api.setFederationCards([
        for (final c in _cards)
          FederationCard(federation: c.federation.text.trim(), number: c.number.text.trim(), validUntil: c.validUntil),
      ]);
      ref.invalidate(profileProvider);
      if (!mounted) return;
      showMessage(context, AppLocalizations.of(context).saved);
      // Onboarding: the router moves on once the profile exists.
      if (!widget.onboarding) context.go('/profile');
    } catch (e) {
      if (mounted) showMessage(context, errorMessage(context, e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickDate(_CardDraft card) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: card.validUntil ?? DateTime(now.year, 12, 31),
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 10),
    );
    if (picked != null) setState(() => card.validUntil = picked);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // At onboarding there is no profile yet, except for players created before the sex was asked.
    final existing = ref.watch(profileProvider).value;
    _fill(existing);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.onboarding ? l10n.completeProfileTitle : l10n.editProfile),
        actions: [
          if (widget.onboarding)
            TextButton(onPressed: () => ref.read(authProvider.notifier).signOut(), child: Text(l10n.signOut)),
        ],
      ),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (widget.onboarding) ...[
                Text(existing != null ? l10n.genderMissingBody : l10n.completeProfileBody),
                const SizedBox(height: 16),
              ],
              TextFormField(
                controller: _firstName,
                decoration: InputDecoration(labelText: l10n.firstName),
                textCapitalization: TextCapitalization.words,
                validator: (v) => Validators.required(l10n, v),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _lastName,
                decoration: InputDecoration(labelText: l10n.lastName),
                textCapitalization: TextCapitalization.words,
                validator: (v) => Validators.required(l10n, v),
              ),
              const SizedBox(height: 12),
              TextFormField(controller: _nickname, decoration: InputDecoration(labelText: l10n.nickname)),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phone,
                decoration: InputDecoration(labelText: l10n.phone),
                keyboardType: TextInputType.phone,
                validator: (v) => Validators.required(l10n, v),
              ),
              const SizedBox(height: 16),
              FormField<Gender>(
                initialValue: _gender,
                validator: (_) => _gender == null ? l10n.genderRequired : null,
                builder: (field) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l10n.gender, style: Theme.of(context).textTheme.labelLarge),
                    const SizedBox(height: 6),
                    SegmentedButton<Gender>(
                      emptySelectionAllowed: true,
                      segments: [
                        ButtonSegment(value: Gender.male, label: Text(l10n.male)),
                        ButtonSegment(value: Gender.female, label: Text(l10n.female)),
                      ],
                      selected: {?_gender},
                      onSelectionChanged: (v) {
                        setState(() => _gender = v.firstOrNull);
                        field.didChange(_gender);
                      },
                    ),
                    const SizedBox(height: 4),
                    Text(
                      field.errorText ?? l10n.genderHint,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: field.hasError ? Theme.of(context).colorScheme.error : null,
                          ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<PlayingSide>(
                initialValue: _side,
                decoration: InputDecoration(labelText: l10n.playingSide),
                items: [
                  for (final side in [PlayingSide.unspecified, PlayingSide.right, PlayingSide.left, PlayingSide.both])
                    DropdownMenuItem(value: side, child: Text(_sideLabel(l10n, side))),
                ],
                onChanged: (v) => setState(() => _side = v ?? PlayingSide.unspecified),
              ),
              // A different address for the clubs is optional (empty = the sign-in email): not asked at
              // onboarding, where it looked like the email was requested twice.
              if (!widget.onboarding) ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _contactEmail,
                  decoration: InputDecoration(labelText: l10n.contactEmail, helperText: l10n.contactEmailHint, helperMaxLines: 3),
                  keyboardType: TextInputType.emailAddress,
                  validator: (v) => v == null || v.trim().isEmpty ? null : Validators.email(l10n, v),
                ),
              ],
              const SizedBox(height: 12),
              DropdownButtonFormField<double?>(
                initialValue: _level,
                decoration: InputDecoration(labelText: l10n.declaredLevel),
                items: [
                  DropdownMenuItem(value: null, child: Text(l10n.levelNotSet)),
                  for (final level in playingLevels)
                    DropdownMenuItem(value: level, child: Text(levelText(l10n, level))),
                ],
                onChanged: (value) => setState(() => _level = value),
              ),
              const SizedBox(height: 24),
              Text(l10n.federationCards, style: Theme.of(context).textTheme.titleMedium),
              Text(l10n.federationCardsHint, style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 8),
              for (final card in _cards) _cardEditor(l10n, card),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => setState(() => _cards.add(_CardDraft(TextEditingController(), TextEditingController(), null))),
                  icon: const Icon(Icons.add),
                  label: Text(l10n.addCard),
                ),
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _busy ? null : _save,
                child: _busy
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(l10n.save),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _sideLabel(AppLocalizations l10n, PlayingSide side) => switch (side) {
        PlayingSide.right => l10n.sideRight,
        PlayingSide.left => l10n.sideLeft,
        PlayingSide.both => l10n.sideBoth,
        PlayingSide.unspecified => l10n.sideUnspecified,
      };

  Widget _cardEditor(AppLocalizations l10n, _CardDraft card) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                children: [
                  TextFormField(
                    controller: card.federation,
                    decoration: InputDecoration(labelText: l10n.federation, hintText: 'FITP'),
                    textCapitalization: TextCapitalization.characters,
                    validator: (v) => Validators.required(l10n, v),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: card.number,
                    decoration: InputDecoration(labelText: l10n.cardNumber),
                    validator: (v) => Validators.required(l10n, v),
                  ),
                  const SizedBox(height: 8),
                  InkWell(
                    onTap: () => _pickDate(card),
                    child: InputDecorator(
                      decoration: InputDecoration(labelText: l10n.validUntil, suffixIcon: const Icon(Icons.event)),
                      child: Text(card.validUntil == null ? '—' : formatDate(context, card.validUntil!)),
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: l10n.removeCard,
              icon: const Icon(Icons.delete_outline),
              onPressed: () => setState(() {
                _cards.remove(card);
                card.dispose();
              }),
            ),
          ],
        ),
      ),
    );
  }
}
