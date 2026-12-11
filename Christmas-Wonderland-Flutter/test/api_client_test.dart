import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:christmas_wonderland/models/participant.dart';
import 'package:christmas_wonderland/services/api_client.dart';
import 'package:christmas_wonderland/services/secure_storage_service.dart';

class _FakeStorage extends SecureStorageService {
  String? _token = 'test-jwt';
  Participant? _user;

  @override
  Future<String?> getToken() async => _token;

  @override
  Future<Participant?> getUser() async => _user;

  @override
  Future<void> saveSession(String token, Participant user) async {
    _token = token;
    _user = user;
  }

  @override
  Future<void> clearSession() async {
    _token = null;
    _user = null;
  }
}

class _MockAdapter implements HttpClientAdapter {
  final int statusCode;
  final dynamic body;

  _MockAdapter(this.statusCode, this.body);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString(
      body is String ? body as String : '{}',
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test('loginWithGoogle throws AuthForbiddenException on 403', () async {
    final dio = Dio(BaseOptions(baseUrl: 'http://localhost:3000'));
    dio.httpClientAdapter = _MockAdapter(403, '{"message":"Forbidden"}');

    final client = ApiClient(storage: _FakeStorage(), dio: dio);

    expect(
      () => client.loginWithGoogle('bad-token'),
      throwsA(isA<AuthForbiddenException>()),
    );
  });

  test('createPick throws PickConflictException on 409', () async {
    final dio = Dio(BaseOptions(baseUrl: 'http://localhost:3000'));
    dio.httpClientAdapter = _MockAdapter(409, '{"message":"Already taken"}');

    final client = ApiClient(storage: _FakeStorage(), dio: dio);

    expect(
      () => client.createPick(2),
      throwsA(isA<PickConflictException>()),
    );
  });

  test('createPick throws PickValidationException on 400', () async {
    final dio = Dio(BaseOptions(baseUrl: 'http://localhost:3000'));
    dio.httpClientAdapter =
        _MockAdapter(400, '{"message":"Please choose a different card"}');

    final client = ApiClient(storage: _FakeStorage(), dio: dio);

    expect(
      () => client.createPick(3),
      throwsA(isA<PickValidationException>()),
    );
  });
}
