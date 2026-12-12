import 'dart:convert';

import 'package:dicho/api.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'Restores a saved login and rotates once for concurrent expired requests',
    () async {
      FlutterSecureStorage.setMockInitialValues({});
      final user = {'id': 1, 'name': 'Thu Hà', 'username': 'thuha'};
      final session = {
        'user': user,
        'accessToken': 'old',
        'refreshToken': 'first',
      };
      var renewals = 0;
      http.Response reply(Object value, [int status = 200]) =>
          http.Response.bytes(utf8.encode(jsonEncode(value)), status);
      final client = MockClient((req) async {
        switch (req.url.path) {
          case '/it4788/user/login/':
            return reply({'data': session});
          case '/it4788/user/refresh-token/':
            renewals++;
            expect(jsonDecode(req.body)['refreshToken'], 'first');
            await Future<void>.delayed(const Duration(milliseconds: 5));
            return reply({
              'data': {'accessToken': 'new', 'refreshToken': 'next'},
            });
          default:
            if (req.headers['Authorization'] == 'Bearer old') {
              return reply({
                'code': '00011',
                'message': 'Phiên đã hết hạn.',
              }, 401);
            }
            expect(req.headers['Authorization'], 'Bearer new');
            return reply({'data': req.url.path.endsWith('/user/') ? user : []});
        }
      });
      final api = Api(client: client);
      await api.login('thu@example.test', 'password');
      await Future.wait([api.get('shopping'), api.get('fridge')]);
      expect(renewals, 1);
      final restored = Api(client: client);
      await restored.restore();
      expect(restored.user['username'], 'thuha');
    },
  );

  test('An invalid stored session returns to sign-in', () async {
    FlutterSecureStorage.setMockInitialValues({
      'dicho.session.http://localhost/it4788/': jsonEncode({
        'accessToken': 'gone',
        'refreshToken': 'gone',
      }),
    });
    final api = Api(
      baseUrl: 'http://localhost/it4788',
      client: MockClient(
        (_) async => http.Response('{"code":"00011","message":"expired"}', 401),
      ),
    );
    await api.restore();
    expect(api.signedIn, isFalse);
    expect(
      await const FlutterSecureStorage().read(
        key: 'dicho.session.http://localhost/it4788/',
      ),
      isNull,
    );
  });
  test('Malformed saved credentials recover to sign-in', () async {
    FlutterSecureStorage.setMockInitialValues({
      'dicho.session.http://localhost/it4788/': '{broken',
    });
    final api = Api(baseUrl: 'http://localhost/it4788');
    await api.restore();
    expect(api.signedIn, isFalse);
  });
}
