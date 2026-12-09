import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nopqueue_players/core/location.dart';
import 'package:nopqueue_players/data/models.dart';
import 'package:nopqueue_players/features/clubs/find_clubs_page.dart';
import 'package:nopqueue_players/l10n/app_localizations.dart';
import 'package:nopqueue_players/state.dart';

Widget _page(MyLocation location, {List<MyClub> myClubs = const []}) => ProviderScope(
      overrides: [
        myLocationProvider.overrideWith((ref) async => location),
        myClubsProvider.overrideWith((ref) async => myClubs),
        clubSearchProvider.overrideWith((ref, search) async => const [
              ClubDirectoryEntry('far', 'Padel Napoli', false, city: 'Napoli', latitude: 40.8518, longitude: 14.2681),
              ClubDirectoryEntry('nowhere', 'Club senza mappa', false),
              ClubDirectoryEntry('near', 'Acme Corp', true,
                  city: 'Cassino', latitude: 41.4921, longitude: 13.8318, address: 'Via dello Sport 10', courts: 4, coveredCourts: 2),
            ]),
      ],
      child: const MaterialApp(
        locale: Locale('it'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: FindClubsPage(),
      ),
    );

void main() {
  // The cards have a cover photo: a tall screen keeps all three on it.
  setUp(() {
    final binding = TestWidgetsFlutterBinding.ensureInitialized();
    binding.platformDispatcher.views.first.physicalSize = const Size(1080, 3600);
    binding.platformDispatcher.views.first.devicePixelRatio = 2.5;
  });
  tearDown(() => TestWidgetsFlutterBinding.ensureInitialized().platformDispatcher.views.first.resetPhysicalSize());

  testWidgets('with the phone position, clubs show the distance and the nearest comes first', (tester) async {
    await tester.pumpWidget(_page(const MyLocation.at(GeoPoint(41.9028, 12.4964)))); // Rome
    await tester.pumpAndSettle();

    expect(find.text('Via dello Sport 10, Cassino · 120 km'), findsOneWidget);
    expect(find.text('4 campi · 2 al coperto'), findsOneWidget);
    expect(find.text('Napoli · 188 km'), findsOneWidget);
    final acme = tester.getTopLeft(find.text('Acme Corp')).dy;
    final napoli = tester.getTopLeft(find.text('Padel Napoli')).dy;
    final nowhere = tester.getTopLeft(find.text('Club senza mappa')).dy;
    expect(acme < napoli && napoli < nowhere, isTrue);
  });

  testWidgets('without permission the page says how to get distances', (tester) async {
    await tester.pumpWidget(_page(const MyLocation.none(LocationProblem.denied)));
    await tester.pumpAndSettle();

    expect(find.text('Consenti la posizione per vedere quanto distano i club.'), findsOneWidget);
    expect(find.text('Via dello Sport 10, Cassino'), findsOneWidget);
  });

  testWidgets('a player with no club is told to link to one', (tester) async {
    await tester.pumpWidget(_page(const MyLocation.none(LocationProblem.denied)));
    await tester.pumpAndSettle();
    expect(find.text('Ti diamo il benvenuto su NopQueue!'), findsOneWidget);
  });
}
