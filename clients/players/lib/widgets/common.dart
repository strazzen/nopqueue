import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/api_exception.dart';
import '../core/assets.dart';
import '../l10n/app_localizations.dart';
import '../theme.dart';

/// The NopQueue K mark.
class NopQueueMark extends StatelessWidget {
  const NopQueueMark({super.key, this.size = 72});

  final double size;

  @override
  Widget build(BuildContext context) =>
      Image.asset('assets/brand/nopqueue_mark.png', height: size, semanticLabel: 'NopQueue');
}

/// Logo, name and tagline on top of the auth pages.
class NopQueueHeader extends StatelessWidget {
  const NopQueueHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return Column(
      children: [
        const NopQueueMark(size: 88),
        const SizedBox(height: 12),
        ShaderMask(
          shaderCallback: (bounds) => NopQueueColors.gradient.createShader(bounds),
          child: Text('NOPQUEUE', style: text.headlineMedium?.copyWith(fontWeight: FontWeight.w800, letterSpacing: 4, color: Colors.white)),
        ),
        Text(l10n.tagline.toUpperCase(), style: text.labelSmall?.copyWith(letterSpacing: 2)),
      ],
    );
  }
}

/// The message to show for an error thrown by the API layer. The API words its rule violations
/// (409) in English: pass [conflict] to show the action's own translated message instead.
String errorMessage(BuildContext context, Object error, {String? conflict}) {
  final l10n = AppLocalizations.of(context);
  final api = ApiException.from(error);
  if (api.isNetwork) return l10n.networkError;
  // A document the club requires is missing, rejected or expired: say so, whatever the action.
  if (api.hasCode('documents.required')) return l10n.documentsRequiredError;
  if (api.hasCode('documents.required.player')) return l10n.documentsRequiredPlayerError;
  if (conflict != null && api.statusCode == 409) return conflict;
  return api.message ?? l10n.genericError;
}

void showMessage(BuildContext context, String message, {bool error = false}) {
  final scheme = Theme.of(context).colorScheme;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message),
      backgroundColor: error ? scheme.error : null,
      behavior: SnackBarBehavior.floating,
    ));
}

class LoadingView extends StatelessWidget {
  const LoadingView({super.key});

  @override
  Widget build(BuildContext context) => const Center(child: CircularProgressIndicator());
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded, size: 48, color: Theme.of(context).colorScheme.error),
            const SizedBox(height: 12),
            Text(errorMessage(context, error), textAlign: TextAlign.center),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: onRetry, child: Text(AppLocalizations.of(context).retry)),
          ],
        ),
      ),
    );
  }
}

/// An icon, a title and a line of text for empty lists.
class EmptyView extends StatelessWidget {
  const EmptyView({super.key, required this.icon, required this.title, required this.body, this.action});

  final IconData icon;
  final String title;
  final String body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 16),
            Text(title, style: text.titleMedium, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(body, style: text.bodyMedium, textAlign: TextAlign.center),
            if (action != null) ...[const SizedBox(height: 20), action!],
          ],
        ),
      ),
    );
  }
}

/// The padel level scale: 1.0 to 7.0 in steps of 0.5.
const playingLevels = [1.0, 1.5, 2.0, 2.5, 3.0, 3.5, 4.0, 4.5, 5.0, 5.5, 6.0, 6.5, 7.0];

/// The band of a level and its step inside it: the first score of a band is "base", the second
/// "pieno", the third "avanzato" (e.g. 3.0 = Intermedio pieno).
String levelName(AppLocalizations l10n, double level) {
  final (band, start) = switch (level) {
    < 2.5 => (l10n.levelBeginner, 1.0),
    < 4 => (l10n.levelIntermediate, 2.5),
    < 5 => (l10n.levelAdvanced, 4.0),
    < 6 => (l10n.levelCompetitive, 5.0),
    _ => (l10n.levelPro, 6.0),
  };
  return switch (((level - start) / 0.5).round()) {
    <= 0 => l10n.levelStepBase(band),
    1 => l10n.levelStepFull(band),
    _ => l10n.levelStepHigh(band),
  };
}

String levelText(AppLocalizations l10n, double? level) =>
    level == null ? l10n.levelNotSet : '${level.toStringAsFixed(1)} · ${levelName(l10n, level)}';

String formatDate(BuildContext context, DateTime date) =>
    DateFormat.yMMMd(Localizations.localeOf(context).toLanguageTag()).format(date.toLocal());

/// Field validators shared by the forms.
abstract final class Validators {
  static String? required(AppLocalizations l10n, String? value) =>
      value == null || value.trim().isEmpty ? l10n.required : null;

  static String? email(AppLocalizations l10n, String? value) {
    if (value == null || value.trim().isEmpty) return l10n.required;
    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value.trim()) ? null : l10n.invalidEmail;
  }

  /// The API's Identity rules: 10+ characters, upper, lower and a digit.
  static String? newPassword(AppLocalizations l10n, String? value) {
    if (value == null || value.isEmpty) return l10n.required;
    final ok = value.length >= 10
        && value.contains(RegExp('[A-Z]'))
        && value.contains(RegExp('[a-z]'))
        && value.contains(RegExp('[0-9]'));
    return ok ? null : l10n.passwordTooWeak;
  }
}

/// A player's photo, or the initials on the NopQueue gradient when there is none.
class PlayerAvatar extends StatelessWidget {
  const PlayerAvatar({super.key, required this.name, this.photoUrl, this.radius = 20});

  final String name;
  final String? photoUrl;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final url = assetUrl(photoUrl);
    final initials = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).take(2).map((w) => w.characters.first).join().toUpperCase();
    return Container(
      width: radius * 2,
      height: radius * 2,
      decoration: const BoxDecoration(shape: BoxShape.circle, gradient: NopQueueColors.gradient),
      alignment: Alignment.center,
      clipBehavior: Clip.antiAlias,
      child: url == null
          ? Text(initials, style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: radius * 0.7))
          : Image.network(url, width: radius * 2, height: radius * 2, fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Text(initials, style: TextStyle(color: Colors.white, fontSize: radius * 0.7))),
    );
  }
}
