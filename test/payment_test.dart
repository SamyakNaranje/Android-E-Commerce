import 'package:flutter_test/flutter_test.dart';
import 'package:beauty_hub/customer_extras.dart';
void main(){
 final now=DateTime.utc(2026,1,1);
 Map fixture()=>{'payment':{'Method':'upi','Status':'pending','OrderID':7,'AmountPaise':49900},'order_status':'pending','pay_by':now.add(const Duration(minutes:30)).toIso8601String(),'upi_id':'shop@bank','upi_uri':'upi://pay?pa=shop%40bank&am=499.00&cu=INR&tn=Order%207'};
 test('accept matching server UPI URI',(){expect(validatedUpi(fixture(),'7',now),isNotNull);});
 test('reject expired, mismatched order, amount and duplicate query',(){expect(validatedUpi(fixture(),'7',now.add(const Duration(hours:1))),isNull);expect(validatedUpi(fixture(),'8',now),isNull);final d=fixture();d['upi_uri']=d['upi_uri'].toString().replaceAll('499.00','1.00');expect(validatedUpi(d,'7',now),isNull);final q=fixture();q['upi_uri']=q['upi_uri'].toString()+'&am=1.00';expect(validatedUpi(q,'7',now),isNull);});
 test('submitted payment cannot be paid again',(){final d=fixture();d['payment']['Status']='submitted';expect(validatedUpi(d,'7',now),isNull);});
 test('reference format',(){expect(validReference('ABC-123'),isTrue);expect(validReference('ABC 123'),isFalse);});
}
