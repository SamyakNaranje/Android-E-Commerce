import 'package:flutter_test/flutter_test.dart';
import 'package:beauty_hub/api.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
void main(){
 test('backend probe checks health and catalog without credentials',()async{
 final paths=<String>[];
 final api=BeautyApi(Uri.parse('https://example.com'),client:MockClient((r)async{
 paths.add(r.url.path);expect(r.headers['cookie'],isNull);
 return http.Response(r.url.path=='/health'?'{}':'{"items":[]}',200);
 }));
 await api.checkBackend();expect(paths,['/health','/api/products']);api.close();
 });
 test('health failure stops probe',()async{
 final api=BeautyApi(Uri.parse('https://example.com'),client:MockClient((r)async{expect(r.url.path,'/health');return http.Response('',503);}));
 await expectLater(api.checkBackend(),throwsA(isA<ApiException>()));api.close();
 });
}
