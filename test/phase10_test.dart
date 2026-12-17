import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:beauty_hub/main.dart';
import 'package:beauty_hub/customer.dart';
import 'package:beauty_hub/customer_extras.dart';
import 'package:beauty_hub/api.dart';
import 'package:beauty_hub/delivery.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main(){
 testWidgets('login screen and guest entry render', (tester) async {
  await tester.pumpWidget(const BeautyHub());
  expect(find.text('Beauty Hub'),findsWidgets);
  expect(find.text('Log in'),findsOneWidget);
  await tester.ensureVisible(find.text('Browse as guest'));
  await tester.pump();
  expect(find.text('Browse as guest'),findsOneWidget);
  await tester.pumpWidget(const SizedBox());
 });
 test('coupon calculations respect minimum and subtotal',(){
  expect(checkoutDiscount(10000,{'percent':10}),1000);
  expect(checkoutDiscount(10000,{'fixed_discount_paise':20000}),10000);
  expect(checkoutDiscount(10000,{'percent':10,'minimum_subtotal_paise':20000}),0);
 });
 test('payment validation rejects wrong amount and expired payment',(){
  final now=DateTime.utc(2026,1,1);
  final data={'payment':{'Method':'upi','Status':'pending','OrderID':7,'AmountPaise':49900},'order_status':'pending','pay_by':now.add(const Duration(minutes:5)).toIso8601String(),'upi_id':'shop@bank','upi_uri':'upi://pay?pa=shop%40bank&am=499.00&cu=INR&tn=Order%207'};
  expect(validatedUpi(data,'7',now),isNotNull);
  expect(validatedUpi(data,'8',now),isNull);
  expect(validatedUpi(data,'7',now.add(const Duration(minutes:6))),isNull);
  data['upi_uri']='upi://pay?pa=shop%40bank&am=1.00&cu=INR&tn=Order%207';
  expect(validatedUpi(data,'7',now),isNull);
 });
 test('unauthorized admin request remains rejected',()async{
  final api=BeautyApi(Uri.parse('https://example.com'),client:MockClient((r)async=>http.Response('{"error":"Forbidden"}',403)));
  await expectLater(api.request('/api/admin/dashboard'),throwsA(isA<ApiException>().having((e)=>e.status,'status',403)));
  api.close();
 });
 test('unpaid delivery cannot complete',(){expect(deliveryActions({'mine':true,'status':'shipped','amount_paise':49900,'payment_status':'pending'}),isNot(contains('delivered')));});
}
