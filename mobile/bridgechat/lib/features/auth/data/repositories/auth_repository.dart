import '../../../../core/network/dio_client.dart';
import '../../../../core/network/token_storage.dart';
import '../models/user_model.dart';

class AuthRepository {
  AuthRepository({required this.dioClient, required this.tokenStorage});

  final DioClient dioClient;
  final TokenStorage tokenStorage;

  Future<bool> hasStoredSession() async {
    final access = await tokenStorage.getAccessToken();
    final refresh = await tokenStorage.getRefreshToken();
    return (access != null && access.isNotEmpty) ||
        (refresh != null && refresh.isNotEmpty);
  }

  Future<UserModel> login({
    required String email,
    required String password,
  }) async {
    final response = await dioClient.dio.post<Map<String, dynamic>>(
      '/auth/login',
      data: {'email': email.trim(), 'password': password},
    );
    final data = response.data!;
    await tokenStorage.saveTokens(
      accessToken: data['access_token'] as String,
      refreshToken: data['refresh_token'] as String,
    );
    return UserModel.fromJson(data['user'] as Map<String, dynamic>);
  }

  Future<UserModel> register({
    required String email,
    required String username,
    required String displayName,
    required String password,
  }) async {
    final response = await dioClient.dio.post<Map<String, dynamic>>(
      '/auth/register',
      data: {
        'email': email.trim(),
        'username': username.trim(),
        'display_name': displayName.trim(),
        'password': password,
      },
    );
    final data = response.data!;
    await tokenStorage.saveTokens(
      accessToken: data['access_token'] as String,
      refreshToken: data['refresh_token'] as String,
    );
    return UserModel.fromJson(data['user'] as Map<String, dynamic>);
  }

  Future<UserModel> getMe() async {
    final response = await dioClient.dio.get<Map<String, dynamic>>('/users/me');
    return UserModel.fromJson(response.data!);
  }

  Future<List<UserModel>> searchUsers(String query) async {
    final response = await dioClient.dio.get<List<dynamic>>(
      '/users/search',
      queryParameters: {'q': query.trim()},
    );
    final list = response.data ?? <dynamic>[];
    return list
        .map((item) => UserModel.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<void> logout() async {
    try {
      await dioClient.dio.post<void>('/auth/logout');
    } catch (_) {
      // Clear local tokens even if server call fails
    } finally {
      await tokenStorage.clearTokens();
    }
  }
}
