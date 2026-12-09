import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'core/api_client.dart';
import 'core/api_exception.dart';
import 'core/token_store.dart';
import 'data/booking_models.dart';
import 'data/bookings_api.dart';
import 'data/documents_api.dart';
import 'data/identity_api.dart';
import 'data/members_api.dart';
import 'data/messaging.dart';
import 'data/push_api.dart';
import 'core/push.dart';
import 'data/models.dart';

// ─── Infrastructure ──────────────────────────────────────────────────────

final tokenStoreProvider = Provider<TokenStore>((ref) => TokenStore());

final apiClientProvider = Provider<ApiClient>((ref) => ApiClient(
      ref.watch(tokenStoreProvider),
      onSessionExpired: () => ref.read(authProvider.notifier).sessionExpired(),
      language: () =>
          ref.read(localeProvider)?.languageCode ?? WidgetsBinding.instance.platformDispatcher.locale.languageCode,
    ));

final identityApiProvider = Provider<IdentityApi>((ref) => IdentityApi(ref.watch(apiClientProvider)));
final membersApiProvider = Provider<MembersApi>((ref) => MembersApi(ref.watch(apiClientProvider)));
final bookingsApiProvider = Provider<BookingsApi>((ref) => BookingsApi(ref.watch(apiClientProvider)));
final messagingApiProvider = Provider<MessagingApi>((ref) => MessagingApi(ref.watch(apiClientProvider)));
final pushApiProvider = Provider<PushApi>((ref) => PushApi(ref.watch(apiClientProvider)));
final documentsApiProvider = Provider<DocumentsApi>((ref) => DocumentsApi(ref.watch(apiClientProvider)));

// ─── Session ─────────────────────────────────────────────────────────────

enum AuthStatus { unknown, signedOut, signedIn }

class AuthController extends Notifier<AuthStatus> {
  @override
  AuthStatus build() {
    _restore();
    return AuthStatus.unknown;
  }

  Future<void> _restore() async {
    final tokens = await ref.read(tokenStoreProvider).read();
    state = tokens == null ? AuthStatus.signedOut : AuthStatus.signedIn;
  }

  Future<void> signIn(String email, String password) async {
    final tokens = await ref.read(identityApiProvider).signIn(email.trim(), password);
    await ref.read(tokenStoreProvider).write(tokens);
    state = AuthStatus.signedIn;
  }

  Future<void> signOut() async {
    // This device stops receiving the player's pushes (best effort: signing out never fails for it).
    final pushToken = await PushService.currentToken();
    if (pushToken != null) {
      try {
        await ref.read(pushApiProvider).removeDevice(pushToken);
      } catch (_) {}
    }
    await ref.read(tokenStoreProvider).clear();
    state = AuthStatus.signedOut;
  }

  /// The account no longer exists: nothing to tell the server.
  Future<void> accountDeleted() async {
    await ref.read(tokenStoreProvider).clear();
    state = AuthStatus.signedOut;
  }

  /// The refresh token was rejected: back to sign in.
  void sessionExpired() => state = AuthStatus.signedOut;
}

final authProvider = NotifierProvider<AuthController, AuthStatus>(AuthController.new);

// ─── Player data ─────────────────────────────────────────────────────────

/// The signed-in player's profile; null when the player has not created it yet (or is signed out).
final profileProvider = FutureProvider<PlayerProfile?>((ref) async {
  if (ref.watch(authProvider) != AuthStatus.signedIn) return null;
  try {
    return await ref.read(membersApiProvider).getMyProfile();
  } on ApiException catch (e) {
    if (e.isNotFound) return null;
    rethrow;
  }
});

final myClubsProvider = FutureProvider<List<MyClub>>((ref) async {
  if (ref.watch(authProvider) != AuthStatus.signedIn) return const [];
  final clubs = await ref.read(membersApiProvider).listMyClubs();
  // Active links first, then alphabetical.
  clubs.sort((a, b) {
    if (a.isActive != b.isActive) return a.isActive ? -1 : 1;
    return a.clubName.toLowerCase().compareTo(b.clubName.toLowerCase());
  });
  return clubs;
});

final invitationsProvider = FutureProvider<List<MyInvitation>>((ref) async {
  if (ref.watch(authProvider) != AuthStatus.signedIn) return const [];
  return ref.read(membersApiProvider).listMyInvitations();
});

final clubSearchProvider = FutureProvider.family<List<ClubDirectoryEntry>, String>((ref, search) async {
  ref.watch(myClubsProvider); // linked flags change when the player links or leaves
  return ref.read(membersApiProvider).searchClubs(search);
});

/// The opinions other players gave me, with who gave them.
final receivedRatingsProvider = FutureProvider<List<PlayerRating>>((ref) async {
  if (ref.watch(authProvider) != AuthStatus.signedIn) return const [];
  return ref.read(membersApiProvider).listReceivedRatings();
});

/// A club's public card and its last 30 days of activity, for the club page.
final clubCardProvider = FutureProvider.family<ClubCard, String>(
  (ref, clubId) => ref.read(membersApiProvider).getClubCard(clubId),
);
final clubActivityProvider = FutureProvider.family<ClubActivity, String>(
  (ref, clubId) => ref.read(bookingsApiProvider).getClubActivity(clubId),
);

// ─── Messages ────────────────────────────────────────────────────────────

/// My conversations, latest activity first.
final conversationsProvider = FutureProvider<List<ConversationSummary>>((ref) async {
  if (ref.watch(authProvider) != AuthStatus.signedIn) return const [];
  return ref.read(messagingApiProvider).listConversations();
});

final announcementsProvider = FutureProvider<List<Announcement>>((ref) async {
  if (ref.watch(authProvider) != AuthStatus.signedIn) return const [];
  return ref.read(messagingApiProvider).listAnnouncements();
});

/// Which pushes the player wants (all on until changed).
final pushPreferencesProvider = FutureProvider<PushPreferences>((ref) async => ref.read(pushApiProvider).getPreferences());

/// Badge of the Messages tab; refreshed periodically by the home shell.
final unreadCountsProvider = FutureProvider<UnreadCounts>((ref) async {
  if (ref.watch(authProvider) != AuthStatus.signedIn) return UnreadCounts.none;
  if (await ref.watch(profileProvider.future) == null) return UnreadCounts.none;
  return ref.read(messagingApiProvider).unread();
});

/// After linking, leaving or answering an invitation everything about clubs is stale.
void refreshClubs(WidgetRef ref) {
  ref.invalidate(myClubsProvider);
  ref.invalidate(invitationsProvider);
  ref.invalidate(myClubDocumentsProvider);
}

// ─── Documents ───────────────────────────────────────────────────────────

/// My documents, with what each club that asks for them decided.
final myDocumentsProvider = FutureProvider<List<MyDocument>>((ref) async {
  if (await ref.watch(profileProvider.future) == null) return const [];
  return ref.read(documentsApiProvider).listMine();
});

/// My clubs that ask for documents and where I stand (blocked clubs first).
final myClubDocumentsProvider = FutureProvider<List<MyClubDocuments>>((ref) async {
  if (await ref.watch(profileProvider.future) == null) return const [];
  return ref.read(documentsApiProvider).myClubs();
});

void refreshDocuments(WidgetRef ref) {
  ref.invalidate(myDocumentsProvider);
  ref.invalidate(myClubDocumentsProvider);
}

// ─── Bookings ────────────────────────────────────────────────────────────

/// My upcoming bookings in every club, soonest first.
final myBookingsProvider = FutureProvider<List<MyBooking>>((ref) async {
  if (ref.watch(authProvider) != AuthStatus.signedIn) return const [];
  return ref.read(bookingsApiProvider).listMyBookings();
});

/// Every booking of mine, most recent first: the played ones give the history and the results to enter.
final pastBookingsProvider = FutureProvider<List<MyBooking>>((ref) async {
  if (ref.watch(authProvider) != AuthStatus.signedIn) return const [];
  return ref.read(bookingsApiProvider).listMyBookings(includePast: true);
});

/// One of my bookings by id, past ones included (a push or the history may open it).
final myBookingProvider = FutureProvider.family<MyBooking, String>(
  (ref, bookingId) => ref.read(bookingsApiProvider).getMyBooking(bookingId),
);

/// Matches with a confirmed result, won and lost.
final myMatchStatsProvider = FutureProvider<MyMatchStats>((ref) async => ref.read(bookingsApiProvider).getStats());

/// An open match of one of my clubs, with my level there (club level, else declared) and my sex.
class OpenMatch {
  const OpenMatch(this.clubName, this.myLevel, this.booking, {this.myGender, this.mySide = PlayingSide.unspecified});

  final String clubName;
  final double? myLevel;
  final Gender? myGender;
  final PlayingSide mySide;
  final Booking booking;

  bool get levelFits => booking.levelFits(myLevel);

  /// "Adatta a te": level range, category and the side looked for.
  bool get fits => levelFits && booking.categoryFits(myGender) && booking.sideFits(mySide);
}

/// Upcoming open matches with free seats in all the clubs I am linked to, soonest first.
final openMatchesProvider = FutureProvider<List<OpenMatch>>((ref) async {
  if (ref.watch(authProvider) != AuthStatus.signedIn) return const [];
  final clubs = (await ref.watch(myClubsProvider.future)).where((c) => c.isActive).toList();
  final profile = await ref.watch(profileProvider.future);
  final selfLevel = profile?.selfLevel;
  final api = ref.read(bookingsApiProvider);

  final perClub = await Future.wait(clubs.map((club) async {
    final matches = await api.listOpenMatches(club.clubId);
    return matches.map((m) => OpenMatch(club.clubName, club.clubLevel ?? selfLevel, m,
        myGender: profile?.gender, mySide: profile?.side ?? PlayingSide.unspecified));
  }));
  return perClub.expand((m) => m).toList()..sort((a, b) => a.booking.startsAt.compareTo(b.booking.startsAt));
});

typedef ClubDay = ({String clubId, String date});

final clubDayProvider = FutureProvider.family<List<DayCourt>, ClubDay>(
  (ref, day) => ref.read(bookingsApiProvider).getClubDay(day.clubId, day.date),
);

/// Loaded again every time a page opens it: players join clubs at any moment.
final clubMatesProvider = FutureProvider.autoDispose.family<List<ClubMate>, String>((ref, clubId) async {
  if (ref.watch(authProvider) != AuthStatus.signedIn) return const [];
  return ref.read(bookingsApiProvider).listClubMates(clubId);
});

/// After booking, joining, leaving, cancelling or changing seats.
void refreshBookings(WidgetRef ref) {
  ref.invalidate(myBookingsProvider);
  ref.invalidate(openMatchesProvider);
  ref.invalidate(clubDayProvider);
  ref.invalidate(pastBookingsProvider);
  ref.invalidate(myBookingProvider);
  ref.invalidate(myMatchStatsProvider);
}

// ─── Language ────────────────────────────────────────────────────────────

/// The chosen UI language; null follows the device (Italian or English, English otherwise).
class LocaleController extends Notifier<Locale?> {
  static const _key = 'nopqueue.locale';
  static const _storage = FlutterSecureStorage();

  @override
  Locale? build() {
    _load();
    return null;
  }

  Future<void> _load() async {
    final code = await _storage.read(key: _key);
    if (code != null) state = Locale(code);
  }

  Future<void> set(Locale locale) async {
    state = locale;
    await _storage.write(key: _key, value: locale.languageCode);
  }
}

final localeProvider = NotifierProvider<LocaleController, Locale?>(LocaleController.new);
