import 'dart:convert';
import 'dart:io' show Platform;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'api_config.dart';
import 'api_exception.dart';
import 'token_storage.dart';

enum _RefreshOutcome { refreshed, rejected, transientFailure }

class ApiClient {
  ApiClient(this._tokenStorage) {
    final deviceHeaders = _buildDeviceHeaders();
    _dio = Dio(BaseOptions(
      baseUrl: ApiConfig.baseUrl,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 15),
      headers: deviceHeaders,
    ));

    _refreshDio = Dio(BaseOptions(
      baseUrl: ApiConfig.baseUrl,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 15),
      headers: deviceHeaders,
    ));

    _dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        final token = await _tokenStorage.accessToken;
        if (token != null) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        handler.next(options);
      },
      onError: (error, handler) async {
        final isAuthCall = error.requestOptions.path.startsWith('/auth/');
        final handlesOwnRetry = error.requestOptions.extra[_skipInterceptorRetry] == true;
        if (error.response?.statusCode == 401 && !isAuthCall && !handlesOwnRetry) {
          final outcome = await _refreshAccessToken();
          if (outcome.token != null) {
            error.requestOptions.headers['Authorization'] = 'Bearer ${outcome.token}';
            try {
              final retried = await _dio.fetch(error.requestOptions);
              return handler.resolve(retried);
            } catch (retryErr) {
              if (retryErr is DioException) {
                return handler.next(retryErr);
              }
            }
          } else if (outcome.status == _RefreshOutcome.rejected) {
            onSessionExpired?.call();
          }
        }
        handler.next(error);
      },
    ));
  }

  static const _skipInterceptorRetry = 'skipInterceptorRetry';

  late final Dio _dio;
  late final Dio _refreshDio;
  final TokenStorage _tokenStorage;

  /// Called ONLY when the server explicitly rejects the refresh token (401/403),
  /// never on offline/timeout errors so cached sessions survive poor connectivity.
  void Function()? onSessionExpired;

  static Map<String, String> _buildDeviceHeaders() {
    if (kIsWeb) {
      return const {'X-Device-Platform': 'Web', 'X-Device-Name': 'Web Brauzer'};
    }
    try {
      if (Platform.isAndroid) {
        final ver = Platform.operatingSystemVersion.split(' ').first;
        return {
          'X-Device-Platform': 'Android',
          'X-Device-Name': 'Android ($ver)',
        };
      }
      if (Platform.isIOS) {
        return {
          'X-Device-Platform': 'iOS',
          'X-Device-Name': 'iPhone / iPad',
        };
      }
      return {
        'X-Device-Platform': Platform.operatingSystem,
        'X-Device-Name': 'Ishchi App (${Platform.operatingSystem})',
      };
    } catch (_) {
      return const {'X-Device-Platform': 'Mobile', 'X-Device-Name': 'Ishchi Mobil'};
    }
  }

  /// Checks whether the stored JWT access token is missing or expires within 60 seconds.
  static bool isAccessTokenExpiringSoon(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return true;
      final normalized = base64Url.normalize(parts[1]);
      final payload = jsonDecode(utf8.decode(base64Url.decode(normalized)));
      if (payload is! Map<String, dynamic>) return true;
      final exp = (payload['exp'] as num?)?.toInt();
      if (exp == null) return false;
      final expiresAt = DateTime.fromMillisecondsSinceEpoch(exp * 1000, isUtc: true);
      return expiresAt.isBefore(DateTime.now().toUtc().add(const Duration(seconds: 60)));
    } catch (_) {
      return false;
    }
  }

  /// Proactively refreshes session on cold startup when access token has expired.
  /// Returns `false` ONLY if the server explicitly rejected the refresh token.
  Future<bool> ensureFreshSession() async {
    final access = await _tokenStorage.accessToken;
    if (access == null) return false;
    if (!isAccessTokenExpiringSoon(access)) return true;
    final res = await _refreshAccessToken();
    return res.status != _RefreshOutcome.rejected;
  }

  Future<({ _RefreshOutcome status, String? token })>? _refreshInFlight;

  Future<({ _RefreshOutcome status, String? token })> _refreshAccessToken() {
    return _refreshInFlight ??= _doRefreshAccessToken().whenComplete(() {
      _refreshInFlight = null;
    });
  }

  Future<({ _RefreshOutcome status, String? token })> _doRefreshAccessToken() async {
    final refreshToken = await _tokenStorage.refreshToken;
    if (refreshToken == null) {
      await _tokenStorage.clear();
      return (status: _RefreshOutcome.rejected, token: null);
    }
    try {
      final response = await _refreshDio.post('/auth/refresh', data: {'refreshToken': refreshToken});
      final accessToken = response.data['accessToken'] as String;
      final newRefreshToken = response.data['refreshToken'] as String;
      final userId = response.data['userId'] as int;
      final role = response.data['role'] as String;
      await _tokenStorage.saveSession(
        accessToken: accessToken,
        refreshToken: newRefreshToken,
        userId: userId,
        role: role,
      );
      return (status: _RefreshOutcome.refreshed, token: accessToken);
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      if (code == 401 || code == 403) {
        await _tokenStorage.clear();
        return (status: _RefreshOutcome.rejected, token: null);
      }
      // Network offline or transient 5xx: preserve stored tokens so offline cache still works.
      return (status: _RefreshOutcome.transientFailure, token: null);
    } catch (_) {
      return (status: _RefreshOutcome.transientFailure, token: null);
    }
  }

  Future<Map<String, dynamic>> get(String path, {Map<String, dynamic>? query}) async {
    final response = await _guarded(() => _dio.get(path, queryParameters: query));
    return _asMap(response.data);
  }

  Future<List<dynamic>> getList(String path, {Map<String, dynamic>? query}) async {
    final response = await _guarded(() => _dio.get(path, queryParameters: query));
    return response.data is List ? response.data as List<dynamic> : <dynamic>[];
  }

  Future<List<int>> getBytes(String path) async {
    final response = await _guarded(() => _dio.get<List<int>>(
          path,
          options: Options(responseType: ResponseType.bytes),
        ));
    return response.data ?? const <int>[];
  }

  Future<Map<String, dynamic>> post(String path, {Object? data, Map<String, dynamic>? headers}) async {
    final response = await _guarded(() => _dio.post(
          path,
          data: data,
          options: headers == null ? null : Options(headers: headers),
        ));
    return _asMap(response.data);
  }

  Future<List<dynamic>> postList(String path, {Object? data}) async {
    final response = await _guarded(() => _dio.post(path, data: data));
    return response.data is List ? response.data as List<dynamic> : <dynamic>[];
  }

  Future<List<dynamic>> getListWithHeaders(String path, {Map<String, dynamic>? headers}) async {
    final response = await _guarded(() => _dio.get(
          path,
          options: headers == null ? null : Options(headers: headers),
        ));
    return response.data is List ? response.data as List<dynamic> : <dynamic>[];
  }

  Future<Map<String, dynamic>> patch(String path, {Object? data}) async {
    final response = await _guarded(() => _dio.patch(path, data: data));
    return _asMap(response.data);
  }

  Future<Map<String, dynamic>> deleteReturningMap(String path) async {
    final response = await _guarded(() => _dio.delete(path));
    return _asMap(response.data);
  }

  Future<void> delete(String path) async {
    await _guarded(() => _dio.delete(path));
  }

  static Future<MultipartFile> imagePartFromFile(String filePath) {
    final lower = filePath.toLowerCase();
    final subType = lower.endsWith('.png')
        ? 'png'
        : lower.endsWith('.webp')
            ? 'webp'
            : 'jpeg';
    final fileName = filePath.split(RegExp(r'[/\\]')).last;
    return MultipartFile.fromFile(
      filePath,
      filename: fileName.isEmpty ? 'upload.jpg' : fileName,
      contentType: DioMediaType('image', subType),
    );
  }

  Future<Map<String, dynamic>> postMultipart(String path, Future<FormData> Function() buildFormData) async {
    final response = await _guardedMultipart(path, buildFormData);
    return _asMap(response.data);
  }

  Future<List<dynamic>> postMultipartList(String path, Future<FormData> Function() buildFormData) async {
    final response = await _guardedMultipart(path, buildFormData);
    return response.data is List ? response.data as List<dynamic> : <dynamic>[];
  }

  Future<Response<dynamic>> _guardedMultipart(String path, Future<FormData> Function() buildFormData) async {
    final options = Options(extra: const {_skipInterceptorRetry: true});
    try {
      return await _dio.post(path, data: await buildFormData(), options: options);
    } on DioException catch (error) {
      if (error.response?.statusCode != 401 || path.startsWith('/auth/')) {
        throw _mapError(error);
      }
      final outcome = await _refreshAccessToken();
      if (outcome.token == null) {
        if (outcome.status == _RefreshOutcome.rejected) {
          onSessionExpired?.call();
        }
        throw _mapError(error);
      }
      try {
        return await _dio.post(path, data: await buildFormData(), options: options);
      } on DioException catch (retryError) {
        throw _mapError(retryError);
      }
    }
  }

  Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map<String, dynamic>) return data;
    return <String, dynamic>{};
  }

  Future<Response<dynamic>> _guarded(Future<Response<dynamic>> Function() call) async {
    try {
      return await call();
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  ApiException _mapError(DioException e) {
    final status = e.response?.statusCode;
    final data = e.response?.data;
    if (data is Map<String, dynamic>) {
      final msg = data['message']?.toString();
      final errorCode = data['errorCode']?.toString();
      if (msg != null && msg.isNotEmpty) {
        return ApiException(msg, statusCode: status, errorCode: errorCode);
      }
    }
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.connectionError) {
      return ApiException("Internetga ulanib bo'lmadi. Aloqani tekshiring.", statusCode: status);
    }
    return ApiException("Kutilmagan xatolik yuz berdi. Qaytadan urinib ko'ring.", statusCode: status);
  }
}
