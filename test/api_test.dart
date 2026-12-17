import 'package:flutter_test/flutter_test.dart';
import 'package:beauty_hub/api.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('rejects insecure server', () {
    expect(() => BeautyApi(Uri.parse('http://example.com')), throwsArgumentError);
  });
  test('login preserves cookie and origin', () async {
    final api = BeautyApi(Uri.parse('https://example.com'), client: MockClient((request) async {
      expect(request.headers['origin'], 'https://example.com');
      if (request.url.path.endsWith('/login')) {
        return http.Response('{"message":"logged in"}', 200, headers: {'set-cookie':'session=test-token; HttpOnly; Secure'});
      }
      expect(request.headers['cookie'], 'session=test-token');
      return http.Response('{"role":"customer"}', 200);
    }));
    expect((await api.login('test','password'))['role'], 'customer');
    api.close();
  });
}
