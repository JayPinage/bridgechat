import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/bloc/auth_bloc.dart';
import '../../features/auth/presentation/bloc/auth_state.dart';
import '../../features/auth/presentation/pages/login_page.dart';
import '../../features/auth/presentation/pages/register_page.dart';
import '../../features/auth/presentation/pages/splash_page.dart';
import '../../features/chat_room/presentation/pages/chat_room_page.dart';
import '../../features/chats/domain/entities/chat_entity.dart';
import '../../features/chats/presentation/pages/chats_page.dart';
import '../../features/chats/presentation/pages/user_search_page.dart';
import '../../features/profile/presentation/pages/profile_page.dart';

class AppRouter {
  AppRouter(this._authBloc) {
    _refreshNotifier = _GoRouterRefreshStream(_authBloc.stream);
    router = GoRouter(
      initialLocation: '/splash',
      refreshListenable: _refreshNotifier,
      redirect: (context, state) {
        final authState = _authBloc.state;
        final location = state.matchedLocation;
        final isAuthRoute = location == '/login' || location == '/register';
        final isSplash = location == '/splash';

        if (authState is AuthInitial || authState is AuthLoading) {
          return isSplash || isAuthRoute ? null : '/splash';
        }
        if (authState is AuthUnauthenticated) {
          return isAuthRoute ? null : '/login';
        }
        if (authState is AuthAuthenticated) {
          if (isSplash || isAuthRoute) {
            return '/chats';
          }
          return null;
        }
        return null;
      },
      routes: [
        GoRoute(path: '/splash', builder: (_, _) => const SplashPage()),
        GoRoute(path: '/login', builder: (_, _) => const LoginPage()),
        GoRoute(path: '/register', builder: (_, _) => const RegisterPage()),
        GoRoute(path: '/chats', builder: (_, _) => const ChatsPage()),
        GoRoute(
          path: '/chats/:chatId',
          builder: (_, state) {
            final chatId = state.pathParameters['chatId']!;
            final chat = state.extra is ChatEntity
                ? state.extra as ChatEntity
                : null;
            return ChatRoomPage(chatId: chatId, chat: chat);
          },
        ),
        GoRoute(path: '/search', builder: (_, _) => const UserSearchPage()),
        GoRoute(path: '/profile', builder: (_, _) => const ProfilePage()),
      ],
    );
  }

  final AuthBloc _authBloc;
  late final _GoRouterRefreshStream _refreshNotifier;
  late final GoRouter router;

  void dispose() {
    _refreshNotifier.dispose();
    router.dispose();
  }
}

class _GoRouterRefreshStream extends ChangeNotifier {
  _GoRouterRefreshStream(Stream<dynamic> stream) {
    notifyListeners();
    _subscription = stream.asBroadcastStream().listen((_) {
      notifyListeners();
    });
  }

  late final StreamSubscription<dynamic> _subscription;

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
