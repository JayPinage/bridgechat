import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:get_it/get_it.dart';

import '../../features/auth/data/repositories/auth_repository.dart';
import '../../features/auth/presentation/bloc/auth_bloc.dart';
import '../../features/auth/presentation/bloc/auth_event.dart';
import '../../features/chat_room/data/repositories/message_repository.dart';
import '../../features/chat_room/presentation/bloc/chat_room_bloc.dart';
import '../../features/chats/data/repositories/chat_repository.dart';
import '../../features/chats/presentation/bloc/chat_list_bloc.dart';
import '../network/dio_client.dart';
import '../network/token_storage.dart';
import '../network/websocket_service.dart';

final sl = GetIt.instance;

Future<void> setupDependencies() async {
  // Core
  sl.registerLazySingleton<FlutterSecureStorage>(
    () => const FlutterSecureStorage(),
  );
  sl.registerLazySingleton<TokenStorage>(
    () => TokenStorage(sl<FlutterSecureStorage>()),
  );
  sl.registerLazySingleton<WebSocketService>(
    () => WebSocketService(sl<TokenStorage>()),
  );

  sl.registerLazySingleton<DioClient>(
    () => DioClient(
      tokenStorage: sl<TokenStorage>(),
      onTokenRefreshed: () => sl<WebSocketService>().reconnectWithNewToken(),
      onSessionExpired: () => sl<AuthBloc>().add(const AuthSessionExpired()),
    ),
  );

  // Repositories
  sl.registerLazySingleton<AuthRepository>(
    () => AuthRepository(
      dioClient: sl<DioClient>(),
      tokenStorage: sl<TokenStorage>(),
    ),
  );
  sl.registerLazySingleton<ChatRepository>(
    () => ChatRepository(sl<DioClient>()),
  );
  sl.registerLazySingleton<MessageRepository>(
    () => MessageRepository(sl<DioClient>()),
  );

  // Blocs
  sl.registerLazySingleton<AuthBloc>(
    () => AuthBloc(
      authRepository: sl<AuthRepository>(),
      webSocketService: sl<WebSocketService>(),
    ),
  );
  sl.registerLazySingleton<ChatListBloc>(
    () => ChatListBloc(
      chatRepository: sl<ChatRepository>(),
      webSocketService: sl<WebSocketService>(),
    ),
  );
  sl.registerFactory<ChatRoomBloc>(
    () => ChatRoomBloc(
      messageRepository: sl<MessageRepository>(),
      webSocketService: sl<WebSocketService>(),
    ),
  );
}
