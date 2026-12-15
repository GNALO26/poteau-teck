import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../core/config/sync_config.dart';

abstract class SyncApi {
  Future<Map<String, dynamic>> login({
    required String code,
    required String deviceId,
    required String deviceName,
    required String platform,
    required String appVersion,
  });

  Future<Map<String, dynamic>> push({
    required String token,
    required String deviceId,
    required List<Map<String, dynamic>> operations,
    required bool bootstrap,
  });

  Future<Map<String, dynamic>> pull({
    required String token,
    required String deviceId,
    required int cursor,
    int limit = 200,
  });

  Future<Map<String, dynamic>> state({
    required String token,
    required String deviceId,
  });

  Future<Map<String, dynamic>> allocateRange({
    required String token,
    required String deviceId,
    required String documentType,
    required String requestId,
  });

  Future<Map<String, dynamic>> changeCode({
    required String token,
    required String deviceId,
    required String currentCode,
    required String targetRole,
    required String newCode,
  });

  Future<Map<String, dynamic>> resetCode({
    required String token,
    required String deviceId,
    required String currentCode,
    required String targetRole,
  });

  Future<void> logout({
    required String token,
    required String deviceId,
  });

  Future<Map<String, dynamic>> listUsers({
    required String token,
    required String deviceId,
  });

  Future<Map<String, dynamic>> createUser({
    required String token,
    required String deviceId,
    required String name,
    required String code,
  });

  Future<Map<String, dynamic>> updateUser({
    required String token,
    required String deviceId,
    required String userId,
    String? name,
    bool? isActive,
  });

  Future<Map<String, dynamic>> updateUserCode({
    required String token,
    required String deviceId,
    required String userId,
    required String currentCode,
    required String newCode,
  });

  Future<Map<String, dynamic>> uploadPdf({
    required String token,
    required String deviceId,
    required String documentId,
    required Uint8List bytes,
  });
}

class SyncApiException implements Exception {
  SyncApiException(this.message, {this.statusCode, this.errors});

  final String message;
  final int? statusCode;
  final Map<String, dynamic>? errors;

  bool get isAuthError => statusCode == 401 || statusCode == 403;
  bool get isValidationError => statusCode == 422;

  @override
  String toString() => message;
}

class HttpSyncApi implements SyncApi {
  HttpSyncApi({Dio? dio})
      : _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: SyncConfig.baseUrl,
                connectTimeout: const Duration(seconds: 15),
                receiveTimeout: const Duration(seconds: 30),
                headers: const <String, String>{
                  'Accept': 'application/json',
                  'Content-Type': 'application/json',
                },
              ),
            );

  final Dio _dio;

  Map<String, String> _headers(String token, String deviceId) {
    return <String, String>{
      'Authorization': 'Bearer $token',
      'X-Device-Id': deviceId,
    };
  }

  @override
  Future<Map<String, dynamic>> login({
    required String code,
    required String deviceId,
    required String deviceName,
    required String platform,
    required String appVersion,
  }) async {
    return _request(
      () => _dio.post<Map<String, dynamic>>(
        '/auth/login',
        data: <String, dynamic>{
          'code': code,
          'device': <String, dynamic>{
            'id': deviceId,
            'name': deviceName,
            'platform': platform,
            'app_version': appVersion,
          },
        },
      ),
    );
  }

  @override
  Future<Map<String, dynamic>> push({
    required String token,
    required String deviceId,
    required List<Map<String, dynamic>> operations,
    required bool bootstrap,
  }) {
    return _request(
      () => _dio.post<Map<String, dynamic>>(
        '/sync/push',
        data: <String, dynamic>{
          'schema_version': 1,
          'device_id': deviceId,
          'bootstrap': bootstrap,
          'operations': operations,
        },
        options: Options(headers: _headers(token, deviceId)),
      ),
    );
  }

  @override
  Future<Map<String, dynamic>> pull({
    required String token,
    required String deviceId,
    required int cursor,
    int limit = 200,
  }) {
    return _request(
      () => _dio.get<Map<String, dynamic>>(
        '/sync/pull',
        queryParameters: <String, dynamic>{
          'cursor': cursor,
          'limit': limit,
        },
        options: Options(headers: _headers(token, deviceId)),
      ),
    );
  }

  @override
  Future<Map<String, dynamic>> state({
    required String token,
    required String deviceId,
  }) {
    return _request(
      () => _dio.get<Map<String, dynamic>>(
        '/sync/state',
        options: Options(headers: _headers(token, deviceId)),
      ),
    );
  }

  @override
  Future<Map<String, dynamic>> allocateRange({
    required String token,
    required String deviceId,
    required String documentType,
    required String requestId,
  }) {
    return _request(
      () => _dio.post<Map<String, dynamic>>(
        '/number-ranges/allocate',
        data: <String, dynamic>{
          'document_type': documentType,
          'request_id': requestId,
        },
        options: Options(headers: _headers(token, deviceId)),
      ),
    );
  }

  @override
  Future<Map<String, dynamic>> changeCode({
    required String token,
    required String deviceId,
    required String currentCode,
    required String targetRole,
    required String newCode,
  }) {
    return _request(
      () => _dio.put<Map<String, dynamic>>(
        '/auth/codes',
        data: <String, dynamic>{
          'current_code': currentCode,
          'target_role': targetRole,
          'new_code': newCode,
        },
        options: Options(headers: _headers(token, deviceId)),
      ),
    );
  }

  @override
  Future<Map<String, dynamic>> resetCode({
    required String token,
    required String deviceId,
    required String currentCode,
    required String targetRole,
  }) {
    return _request(
      () => _dio.post<Map<String, dynamic>>(
        '/auth/codes/reset',
        data: <String, dynamic>{
          'current_code': currentCode,
          'target_role': targetRole,
        },
        options: Options(headers: _headers(token, deviceId)),
      ),
    );
  }

  @override
  Future<void> logout({
    required String token,
    required String deviceId,
  }) async {
    await _request(
      () => _dio.post<Map<String, dynamic>>(
        '/auth/logout',
        options: Options(headers: _headers(token, deviceId)),
      ),
    );
  }

  @override
  Future<Map<String, dynamic>> listUsers({
    required String token,
    required String deviceId,
  }) {
    return _request(
      () => _dio.get<Map<String, dynamic>>(
        '/users',
        options: Options(headers: _headers(token, deviceId)),
      ),
    );
  }

  @override
  Future<Map<String, dynamic>> createUser({
    required String token,
    required String deviceId,
    required String name,
    required String code,
  }) {
    return _request(
      () => _dio.post<Map<String, dynamic>>(
        '/users',
        data: <String, dynamic>{
          'name': name,
          'code': code,
        },
        options: Options(headers: _headers(token, deviceId)),
      ),
    );
  }

  @override
  Future<Map<String, dynamic>> updateUser({
    required String token,
    required String deviceId,
    required String userId,
    String? name,
    bool? isActive,
  }) {
    return _request(
      () => _dio.patch<Map<String, dynamic>>(
        '/users/$userId',
        data: <String, dynamic>{
          if (name != null) 'name': name,
          if (isActive != null) 'is_active': isActive,
        },
        options: Options(headers: _headers(token, deviceId)),
      ),
    );
  }

  @override
  Future<Map<String, dynamic>> updateUserCode({
    required String token,
    required String deviceId,
    required String userId,
    required String currentCode,
    required String newCode,
  }) {
    return _request(
      () => _dio.put<Map<String, dynamic>>(
        '/users/$userId/code',
        data: <String, dynamic>{
          'current_code': currentCode,
          'new_code': newCode,
        },
        options: Options(headers: _headers(token, deviceId)),
      ),
    );
  }

  @override
  Future<Map<String, dynamic>> uploadPdf({
    required String token,
    required String deviceId,
    required String documentId,
    required Uint8List bytes,
  }) {
    final FormData form = FormData.fromMap(<String, dynamic>{
      'file': MultipartFile.fromBytes(
        bytes,
        filename: 'facture-$documentId.pdf',
        contentType: DioMediaType('application', 'pdf'),
      ),
    });

    return _request(
      () => _dio.post<Map<String, dynamic>>(
        '/documents/$documentId/pdf',
        data: form,
        options: Options(
          headers: _headers(token, deviceId),
          contentType: 'multipart/form-data',
        ),
      ),
    );
  }

  Future<Map<String, dynamic>> _request(
    Future<Response<Map<String, dynamic>>> Function() call,
  ) async {
    if (!SyncConfig.enabled) {
      throw SyncApiException('Synchronisation non configurée.');
    }

    try {
      final Response<Map<String, dynamic>> response = await call();
      return response.data ?? <String, dynamic>{};
    } on DioException catch (error) {
      final Response<dynamic>? response = error.response;
      final dynamic data = response?.data;

      String message = 'Connexion au serveur impossible.';
      Map<String, dynamic>? errors;

      if (data is Map) {
        final Map<String, dynamic> map = Map<String, dynamic>.from(data);
        message = map['message']?.toString() ?? message;
        final Object? rawErrors = map['errors'];
        if (rawErrors is Map) {
          errors = Map<String, dynamic>.from(rawErrors);
        }
      }

      throw SyncApiException(
        message,
        statusCode: response?.statusCode,
        errors: errors,
      );
    }
  }
}
