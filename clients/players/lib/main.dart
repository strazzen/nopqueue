import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'config.dart';
import 'core/assets.dart';
import 'l10n/app_localizations.dart';
import 'router.dart';
import 'state.dart';
import 'theme.dart';

void main() {
  if (AppConfig.allowDevCertificate) HttpOverrides.global = DevHttpOverrides();
  // Retries hide real errors from the player: a failed call shows an error with a Retry button.
  runApp(ProviderScope(retry: (retryCount, error) => null, child: const NopQueueApp()));
}

class NopQueueApp extends ConsumerWidget {
  const NopQueueApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      debugShowCheckedModeBanner: false,
      theme: nopqueueTheme(Brightness.light),
      darkTheme: nopqueueTheme(Brightness.dark),
      locale: ref.watch(localeProvider),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: ref.watch(routerProvider),
    );
  }
}
