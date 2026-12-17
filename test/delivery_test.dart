import 'package:flutter_test/flutter_test.dart';
import 'package:beauty_hub/delivery.dart';
void main(){
 test('only unassigned packed orders can be accepted by another executive',(){expect(deliveryActions({'status':'packed','unassigned':true}),['accept']);expect(deliveryActions({'status':'packed','unassigned':false}),isEmpty);});
 test('assigned orders require acceptance before dispatch',(){expect(deliveryActions({'mine':true,'status':'packed','assignment_pending':true}),['accept']);expect(deliveryActions({'mine':true,'status':'packed'}),['dispatch']);});
 test('cash must be confirmed before delivery',(){expect(deliveryActions({'mine':true,'status':'shipped','can_mark_payment':true,'amount_paise':50000}),['cash']);expect(deliveryActions({'mine':true,'status':'shipped','payment_status':'paid'}),['delivered']);});
}
