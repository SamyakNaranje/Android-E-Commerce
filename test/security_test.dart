import 'package:flutter_test/flutter_test.dart';
import 'package:beauty_hub/api.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
void main(){
 test('401 clears session and notifies once',()async{
 var count=0;var expired=0;
 final api=BeautyApi(Uri.parse('https://example.com'),client:MockClient((r)async{
 count++;if(count==1)return http.Response('{}',200,headers:{'set-cookie':'session=token; Secure; HttpOnly'});
 if(count==2)return http.Response('{}',401);
 expect(r.headers['cookie'],isNull);return http.Response('{}',200);
 }));
 api.onExpired=()=>expired++;
 await api.request('/api/auth/login',method:'POST');
 await expectLater(api.request('/api/auth/me'),throwsA(isA<ApiException>()));
 await api.request('/api/products');expect(expired,1);api.close();
 });
 test('rejects path traversal and closed client',()async{
 final api=BeautyApi(Uri.parse('https://example.com'),client:MockClient((r)async=>throw StateError('unexpected network')));
 await expectLater(api.request('/api/../private'),throwsArgumentError);
 api.close();await expectLater(api.request('/api/products'),throwsStateError);
 });
}
