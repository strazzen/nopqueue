import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../state.dart';
import '../../widgets/common.dart';

/// Shown while the session and the profile load; the router leaves as soon as they are known.
/// If loading the profile fails, offers a retry (or signing out).
class SplashPage extends ConsumerWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const NopQueueHeader(),
              const SizedBox(height: 40),
              if (profile.hasError && !profile.isLoading) ...[
                ErrorView(error: profile.error!, onRetry: () => ref.invalidate(profileProvider)),
                TextButton(
                  onPressed: () => ref.read(authProvider.notifier).signOut(),
                  child: Text(AppLocalizations.of(context).signOut),
                ),
              ] else
                const CircularProgressIndicator(),
            ],
          ),
        ),
      ),
    );
  }
}
