import 'dart:async';

import 'package:dio/dio.dart';

import '../constants/app_config.dart';
import 'token_storage.dart';

class DioClient {
  DioClient({
    required this.tokenStorage,
    this.onSessionExpired,
    this.onTokenRefreshed,
  }) {
    dio = Dio(
      BaseOptions(
        baseUrl: AppConfig.baseUrl,
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 15),
        headers: {'Content-Type': 'application/json'},
      ),
    );

    _refreshDio = Dio(
      BaseOptions(
        baseUrl: AppConfig.baseUrl,
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 15),
        headers: {'Content-Type': 'application/json'},
      ),
    );

    dio.interceptors.add(
      _AuthInterceptor(
        dio: dio,
        refreshDio: _refreshDio,
        tokenStorage: tokenStorage,
        onSessionExpired: onSessionExpired,
        onTokenRefreshed: onTokenRefreshed,
      ),
    );
  }

  late final Dio dio;
  late final Dio _refreshDio;
  final TokenStorage tokenStorage;
  final void Function()? onSessionExpired;
  final void Function()? onTokenRefreshed;

  static String extractErrorMessage(Object error) {
    if (error is DioException) {
      final data = error.response?.data;
      if (data is Map<String, dynamic> && data['detail'] != null) {
        final detail = data['detail'];
        if (detail is String) return detail;
        if (detail is List && detail.isNotEmpty) {
          final first = detail.first;
          if (first is Map && first['msg'] != null) {
            return first['msg'].toString();
          }
        }
      }
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.receiveTimeout ||
          error.type == DioExceptionType.connectionError) {
        return 'Unable to connect to server. Please check your connection.';
      }
      return error.message ?? 'Request failed';
    }
    return error.toString();
  }
}

class _AuthInterceptor extends Interceptor {
  _AuthInterceptor({
    required this.dio,
    required this.refreshDio,
    required this.tokenStorage,
    this.onSessionExpired,
    this.onTokenRefreshed,
  });

  final Dio dio;
  final Dio refreshDio;
  final TokenStorage tokenStorage;
  final void Function()? onSessionExpired;
  final void Function()? onTokenRefreshed;

  Completer<bool>? _refreshCompleter;

  static const _publicPaths = [
    '/auth/login',
    '/auth/register',
    '/auth/refresh',
  ];

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (!_publicPaths.contains(options.path)) {
      final token = await tokenStorage.getAccessToken();
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
      }
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final statusCode = err.response?.statusCode;
    final requestOptions = err.requestOptions;

    if (statusCode != 401 ||
        _publicPaths.contains(requestOptions.path) ||
        requestOptions.extra['_retried'] == true) {
      return handler.next(err);
    }

    final refreshed = await _refreshTokenSafely();
    if (!refreshed) {
      await tokenStorage.clearTokens();
      onSessionExpired?.call();
      return handler.next(err);
    }

    final newAccessToken = await tokenStorage.getAccessToken();
    requestOptions.headers['Authorization'] = 'Bearer $newAccessToken';
    requestOptions.extra['_retried'] = true;

    try {
      final response = await dio.fetch<dynamic>(requestOptions);
      return handler.resolve(response);
    } on DioException catch (retryErr) {
      return handler.next(retryErr);
    }
  }

  Future<bool> _refreshTokenSafely() async {
    // Guard against concurrent refresh calls
    if (_refreshCompleter != null) {
      return _refreshCompleter!.future;
    }

    final completer = Completer<bool>();
    _refreshCompleter = completer;

    try {
      final refreshToken = await tokenStorage.getRefreshToken();
      if (refreshToken == null || refreshToken.isEmpty) {
        completer.complete(false);
        return false;
      }

      final response = await refreshDio.post<Map<String, dynamic>>(
        '/auth/refresh',
        data: {'refresh_token': refreshToken},
      );

      final data = response.data;
      if (data == null ||
          data['access_token'] == null ||
          data['refresh_token'] == null) {
        completer.complete(false);
        return false;
      }

      await tokenStorage.saveTokens(
        accessToken: data['access_token'] as String,
        refreshToken: data['refresh_token'] as String,
      );
      onTokenRefreshed?.call();
      completer.complete(true);
      return true;
    } catch (_) {
      completer.complete(false);
      return false;
    } finally {
      _refreshCompleter = null;
    }
  }
}
