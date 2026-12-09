import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'features/auth/forgot_password_page.dart';
import 'features/auth/login_page.dart';
import 'features/auth/register_page.dart';
import 'features/auth/reset_password_page.dart';
import 'features/clubs/club_detail_page.dart';
import 'features/clubs/club_info_page.dart';
import 'features/messages/announcement_page.dart';
import 'features/messages/chat_page.dart';
import 'features/messages/messages_page.dart';
import 'features/clubs/club_players_page.dart';
import 'features/clubs/find_clubs_page.dart';
import 'features/clubs/my_clubs_page.dart';
import 'features/home/home_shell.dart';
import 'features/home/splash_page.dart';
import 'features/play/book_court_page.dart';
import 'features/play/booking_detail_page.dart';
import 'features/play/play_page.dart';
import 'features/profile/delete_account_page.dart';
import 'features/profile/documents_page.dart';
import 'features/profile/profile_form_page.dart';
import 'features/profile/profile_page.dart';
import 'features/profile/played_matches_page.dart';
import 'features/profile/received_ratings_page.dart';
import 'state.dart';

const _publicRoutes = {'/login', '/register', '/forgot-password', '/reset-password'};

/// Where the player may be given the session and the profile:
/// unknown → splash; signed out → the auth pages; no profile (or no sex, asked since men's, women's
/// and mixed matches) → onboarding; else the app: the clubs search for a player with no club yet (there is
/// nothing to book or join without one), Play for the others.
String? _redirect(Ref ref, String location) {
  final auth = ref.read(authProvider);
  if (auth == AuthStatus.unknown) return location == '/splash' ? null : '/splash';
  if (auth == AuthStatus.signedOut) return _publicRoutes.contains(location) ? null : '/login';

  final profile = ref.read(profileProvider);
  if (!profile.hasValue) return location == '/splash' ? null : '/splash'; // loading or failed
  if (profile.value?.gender == null) return location == '/onboarding' ? null : '/onboarding';
  if (_publicRoutes.contains(location) || location == '/splash' || location == '/onboarding') {
    final clubs = ref.read(myClubsProvider);
    // isLoading, not just !hasValue: right after signing in the provider reloads but still holds the
    // empty list it had while signed out, which would send a player with clubs to the search.
    if (clubs.isLoading) return location == '/splash' ? null : '/splash';
    final hasClub = clubs.value?.any((c) => c.isActive) ?? true; // if they can't be read, Play as before
    return hasClub ? '/play' : '/find';
  }
  return null;
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.listen(authProvider, (_, _) => refresh.value++);
  ref.listen(profileProvider, (_, _) => refresh.value++);
  ref.listen(myClubsProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, state) => _redirect(ref, state.matchedLocation),
    routes: [
      GoRoute(path: '/splash', builder: (context, state) => const SplashPage()),
      GoRoute(path: '/login', builder: (context, state) => const LoginPage()),
      GoRoute(path: '/register', builder: (context, state) => const RegisterPage()),
      GoRoute(path: '/forgot-password', builder: (context, state) => const ForgotPasswordPage()),
      GoRoute(path: '/reset-password', builder: (context, state) => const ResetPasswordPage()),
      GoRoute(path: '/onboarding', builder: (context, state) => const ProfileFormPage(onboarding: true)),
      GoRoute(path: '/club/:clubId', builder: (context, state) => ClubInfoPage(clubId: state.pathParameters['clubId']!)),
      GoRoute(path: '/chat/:id', builder: (context, state) => ChatPage(conversationId: state.pathParameters['id']!)),
      GoRoute(
        path: '/announcement/:id',
        builder: (context, state) => AnnouncementPage(announcementId: state.pathParameters['id']!),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => HomeShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/play',
              builder: (context, state) => const PlayPage(),
              routes: [
                GoRoute(path: 'book', builder: (context, state) => const BookCourtPage()),
                GoRoute(
                  path: 'booking/:bookingId',
                  builder: (context, state) => BookingDetailPage(bookingId: state.pathParameters['bookingId']!),
                ),
              ],
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/clubs',
              builder: (context, state) => const MyClubsPage(),
              routes: [
                GoRoute(
                  path: ':clubId',
                  builder: (context, state) => ClubDetailPage(clubId: state.pathParameters['clubId']!),
                  routes: [
                    GoRoute(
                      path: 'players',
                      builder: (context, state) => ClubPlayersPage(
                        clubId: state.pathParameters['clubId']!,
                        clubName: state.uri.queryParameters['name'] ?? '',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/messages', builder: (context, state) => const MessagesPage()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/find', builder: (context, state) => const FindClubsPage()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/profile',
              builder: (context, state) => const ProfilePage(),
              routes: [
                GoRoute(path: 'edit', builder: (context, state) => const ProfileFormPage(onboarding: false)),
                GoRoute(path: 'delete', builder: (context, state) => const DeleteAccountPage()),
                GoRoute(path: 'documents', builder: (context, state) => const DocumentsPage()),
                GoRoute(path: 'ratings', builder: (context, state) => const ReceivedRatingsPage()),
                GoRoute(path: 'matches', builder: (context, state) => const PlayedMatchesPage()),
              ],
            ),
          ]),
        ],
      ),
    ],
  );
});
