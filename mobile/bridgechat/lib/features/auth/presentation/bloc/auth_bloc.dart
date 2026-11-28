import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/network/dio_client.dart';
import '../../../../core/network/websocket_service.dart';
import '../../data/repositories/auth_repository.dart';
import 'auth_event.dart';
import 'auth_state.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  AuthBloc({required this.authRepository, required this.webSocketService})
    : super(const AuthInitial()) {
    on<AuthCheckRequested>(_onCheckRequested);
    on<AuthLoginRequested>(_onLoginRequested);
    on<AuthRegisterRequested>(_onRegisterRequested);
    on<AuthLogoutRequested>(_onLogoutRequested);
    on<AuthSessionExpired>(_onSessionExpired);
  }

  final AuthRepository authRepository;
  final WebSocketService webSocketService;

  Future<void> _onCheckRequested(
    AuthCheckRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    try {
      final hasSession = await authRepository.hasStoredSession();
      if (!hasSession) {
        emit(const AuthUnauthenticated());
        return;
      }
      final user = await authRepository.getMe();
      await webSocketService.connect();
      emit(AuthAuthenticated(user));
    } catch (_) {
      emit(const AuthUnauthenticated());
    }
  }

  Future<void> _onLoginRequested(
    AuthLoginRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    try {
      final user = await authRepository.login(
        email: event.email,
        password: event.password,
      );
      await webSocketService.connect();
      emit(AuthAuthenticated(user));
    } catch (e) {
      emit(AuthUnauthenticated(errorMessage: DioClient.extractErrorMessage(e)));
    }
  }

  Future<void> _onRegisterRequested(
    AuthRegisterRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    try {
      final user = await authRepository.register(
        email: event.email,
        username: event.username,
        displayName: event.displayName,
        password: event.password,
      );
      await webSocketService.connect();
      emit(AuthAuthenticated(user));
    } catch (e) {
      emit(AuthUnauthenticated(errorMessage: DioClient.extractErrorMessage(e)));
    }
  }

  Future<void> _onLogoutRequested(
    AuthLogoutRequested event,
    Emitter<AuthState> emit,
  ) async {
    await webSocketService.disconnect();
    await authRepository.logout();
    emit(const AuthUnauthenticated());
  }

  Future<void> _onSessionExpired(
    AuthSessionExpired event,
    Emitter<AuthState> emit,
  ) async {
    await webSocketService.disconnect();
    emit(
      const AuthUnauthenticated(
        errorMessage: 'Session expired. Please sign in again.',
      ),
    );
  }
}
