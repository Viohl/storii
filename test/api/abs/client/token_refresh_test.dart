// setUp reads more clearly without a cascade around the server's listener
// ignore_for_file: cascade_invocations
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:storii/api/abs/client/api_client.dart';
import 'package:storii/api/abs/models/enums.dart';

void main() {
  late HttpServer server;
  late String access;
  late String refresh;
  late int logouts;
  late Future<void> Function(HttpRequest) onRefresh;

  setUp(() async {
    access = 'old';
    refresh = 'r1';
    logouts = 0;
    server = await HttpServer.bind('127.0.0.1', 0);
    server.listen((req) async {
      if (req.uri.path.contains('refresh')) return onRefresh(req);
      final ok = req.headers.value('authorization') == 'Bearer new';
      req.response.statusCode = ok ? 200 : 401;
      await req.response.close();
    });
  });
  tearDown(() => server.close(force: true));

  ApiClient client() => ApiClient(
    baseUrl: Uri.parse('http://127.0.0.1:${server.port}'),
    getAccessToken: () async => access,
    getRefreshToken: () async => refresh,
    onTokensUpdated: (a, r) async {
      access = a;
      refresh = r;
    },
    onTokensFailure: () async => logouts++,
  );

  Future<void> answer(HttpRequest req, int code, [Object? body]) async {
    req.response
      ..statusCode = code
      ..headers.contentType = ContentType.json
      ..write(jsonEncode(body ?? {}));
    await req.response.close();
  }

  Map<String, Object> tokens() => {
    'user': {'accessToken': 'new', 'refreshToken': 'r2'},
  };

  test('a dropped connection does not log out', () async {
    onRefresh = (req) async =>
        (await req.response.detachSocket(writeHeaders: false)).destroy();
    await expectLater(
      client().request<dynamic>('/me', method: HttpMethod.get),
      throwsA(anything),
    );
    expect(logouts, 0);
  });

  test('a refused refresh logs out', () async {
    onRefresh = (req) => answer(req, 401);
    await expectLater(
      client().request<dynamic>('/me', method: HttpMethod.get),
      throwsA(anything),
    );
    expect(logouts, 1);
  });

  test('two clients refreshing at once do not log out', () async {
    var used = false;
    onRefresh = (req) async {
      if (used) return answer(req, 401);
      used = true;
      await Future<void>.delayed(const Duration(milliseconds: 500));
      return answer(req, 200, tokens());
    };
    final results = await Future.wait([
      client().request<dynamic>('/me', method: HttpMethod.get),
      client().request<dynamic>('/me', method: HttpMethod.get),
    ]);
    expect(results.map((r) => r.statusCode), [200, 200]);
    expect(logouts, 0);
  });
}
