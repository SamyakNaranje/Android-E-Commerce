import 'dart:math';
import 'package:flutter/material.dart';
import 'api.dart';
import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'customer_extras.dart';

num checkoutDiscount(num subtotal,Map coupon){
 if(subtotal<(coupon['minimum_subtotal_paise'] as num? ?? 0))return 0;
 final fixed=coupon['fixed_discount_paise'] as num? ?? 0;
 final percent=coupon['percent'] as num? ?? 0;
 final value=fixed>0?fixed:percent>0?(subtotal*percent/100).floor():(coupon['discount_paise'] as num? ?? 0);
 return value.clamp(0,subtotal);
}
String _money(dynamic v)=>'₹'+((v is num?v:0)/100).toStringAsFixed(2);
List<Map<String,dynamic>> _rows(dynamic v)=>v is List?v.whereType<Map>().map((x)=>Map<String,dynamic>.from(x)).toList():[];
Future<Map<String,dynamic>?> editFields(BuildContext context,String title,Map<String,String> fields) async {
  final controllers=fields.map((k,v)=>MapEntry(k,TextEditingController(text:v)));
  try{return await showDialog<Map<String,dynamic>>(context:context,builder:(ctx)=>AlertDialog(title:Text(title),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
    for(final e in controllers.entries) Padding(padding:const EdgeInsets.only(bottom:10),child:TextField(controller:e.value,obscureText:e.key.contains('password'),autocorrect:!e.key.contains('password'),enableSuggestions:!e.key.contains('password'),decoration:InputDecoration(labelText:e.key.replaceAll('_',' ')))),
  ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,controllers.map((k,v)=>MapEntry(k,v.text))),child:const Text('Continue'))]));}
  finally{for(final c in controllers.values){c.dispose();}}
}

class CustomerPage extends StatefulWidget {
  const CustomerPage({super.key,required this.api,required this.section});
  final BeautyApi api;
  final String section;
  @override
  State<CustomerPage> createState()=>_CustomerPageState();
}
class _CustomerPageState extends State<CustomerPage>{
  dynamic data;
  bool busy=false;
  String? error;
  String? checkoutKey;
  int orderPage=1;
  final storage=const FlutterSecureStorage();
  String? retrySlot;
  Map<String,dynamic>? pendingCheckout;
  String get section=>widget.section;
  BeautyApi get api=>widget.api;
  static const paths={'Cart':'/api/cart','Wishlist':'/api/wishlist','Account':'/api/auth/me','Addresses':'/api/addresses','Orders':'/api/orders','Notifications':'/api/notifications','Refunds':'/api/refunds'};
  @override
  void initState(){super.initState();load();}
  Future<void> load() async {
    if(!mounted)return;
    setState((){busy=true;error=null;});
    try{final result=await api.request(section=='Orders'?'/api/orders?page=$orderPage':paths[section]!);if(section=='Cart'){final me=await api.request('/api/auth/me') as Map;if(me['id']==null)throw Exception('Account ID unavailable');retrySlot='checkout:${api.origin.origin}:${me['id']}';final saved=await storage.read(key:retrySlot!);if(saved!=null)pendingCheckout=Map<String,dynamic>.from(jsonDecode(saved) as Map);}if(mounted)setState(()=>data=result);}
    catch(e){if(mounted)setState(()=>error=e.toString());}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> mutate(String path,String method,[Map<String,dynamic>? body]) async {
    if(busy)return;
    setState(()=>busy=true);
    try{await api.request(path,method:method,body:body);await load();}
    catch(e){if(mounted)setState(()=>error=e.toString());}
    finally{if(mounted)setState(()=>busy=false);}
  }
  void open(String s)=>Navigator.push(context,MaterialPageRoute<void>(builder:(_)=>CustomerPage(api:api,section:s)));
  Future<void> form(String title,String path,String method,Map<String,String> fields) async {
    final v=await editFields(context,title,fields);if(v!=null&&mounted)await mutate(path,method,v);
  }
  Future<void> inspect(String title,String path) async {
    try{final result=await api.request(path);if(!mounted)return;await showDialog<void>(context:context,builder:(ctx)=>AlertDialog(title:Text(title),content:SingleChildScrollView(child:Text(_display(result))),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close'))]));}
    catch(e){if(mounted)setState(()=>error=e.toString());}
  }
  String _display(dynamic x){
    if(x is Map)return x.entries.map((e)=>'${e.key}: ${_display(e.value)}').join('\n');
    if(x is List)return x.map(_display).join('\n\n');
    return x?.toString()??'';
  }
  Future<void> checkout() async {
    if(busy)return;
    setState(()=>busy=true);
    try{
      if(retrySlot==null)throw Exception('Account verification required. Refresh cart.');
      if(pendingCheckout==null){
        final fresh=await api.request('/api/cart') as Map;
        if(_rows(fresh['items']).isEmpty||_rows(fresh['items']).any((x)=>x['available']!=true))throw Exception('Remove unavailable products before checkout.');
        if(mounted)setState(()=>data=fresh);
        final me=await api.request('/api/auth/me') as Map;
        final addresses=_rows(await api.request('/api/addresses'));
        final options=await api.request('/api/checkout/options') as Map;
        if(!mounted)return;
        final v=await editFields(context,'Checkout · delivery or pickup',{
          'fulfillment':addresses.isEmpty?'pickup':'delivery','address_id':addresses.isEmpty?'':addresses.first['id'].toString(),
          'recipient':(me['name']??'').toString(),'phone':(me['phone']??'').toString(),'coupon':'','method':options['upi_available']==true?'upi':'cod',
        });
        if(v==null||!mounted)return;
        if(!['delivery','pickup'].contains(v['fulfillment'])||!['upi','cod'].contains(v['method']))throw Exception('Choose delivery/pickup and upi/cod.');
        final addressId=int.tryParse(v['address_id'].toString());
        if(v['fulfillment']=='delivery'&&!addresses.any((a)=>a['id']==addressId))throw Exception('Choose a saved address ID from Addresses.');
        if(v['fulfillment']=='pickup'&&!RegExp(r'^[6-9][0-9]{9}['upi_available']!=true)throw Exception('UPI unavailable.');
                final coupon=v['coupon'].toString().trim().isNotEmpty?await api.request('/api/checkout/coupon',method:'POST',body:{'code':v['coupon']}) as Map:{};
        Map quote={};
        if(v['fulfillment']=='delivery'){
          final a=addresses.firstWhere((a)=>a['id']==addressId);
          quote=await api.request('/api/delivery/${Uri.encodeComponent((a['postal_code']??a['PostalCode']).toString())}?${Uri(queryParameters:{'city':(a['city']??a['City']).toString()}).query}') as Map;
        }
        final subtotal=_rows(data is Map?data['items']:null).fold<num>(0,(a,x)=>a+(x['subtotal_paise'] as num? ?? 0));
        if(v['fulfillment']=='delivery'&&(quote['serviceable']!=true||subtotal<(quote['minimum_order_paise'] as num? ?? 0)||quote['charge_paise'] is! num))throw Exception('Delivery unavailable or minimum order not met.');
        final fee=v['fulfillment']=='pickup'||((quote['free_delivery_above_paise'] as num? ?? 0)>0&&subtotal>=(quote['free_delivery_above_paise'] as num))?0:quote['charge_paise'] as num;
        final discount=checkoutDiscount(subtotal,coupon);
        final total=subtotal-discount+fee;
        if(!mounted)return;
        final confirm=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Confirm order'),content:Text('Place order using ${v['method']} and ${v['fulfillment']}? Subtotal: ${_money(subtotal)}. Coupon discount: ${_money(discount)}. Delivery: ${_money(fee)}. Total: ${_money(total)}. Server recalculates at placement.'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Place order'))]));
        if(confirm!=true||!mounted)return;
        final random=Random.secure();
        checkoutKey=List.generate(16,(_)=>random.nextInt(256).toRadixString(16).padLeft(2,'0')).join();
        pendingCheckout={...v,'address_id':addressId??0,'idempotency_key':checkoutKey};
        await storage.write(key:retrySlot!,value:jsonEncode(pendingCheckout));
      }
      final result=await api.request('/api/checkout',method:'POST',body:pendingCheckout) as Map;
      await storage.delete(key:retrySlot!);
      pendingCheckout=null;checkoutKey=null;
      if(!mounted)return;
      await load();
      if(mounted){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Order #${result['id']} · ${_money(result['TotalPaise'])}')));Navigator.push(context,MaterialPageRoute<void>(builder:(_)=>PaymentPage(api:api,id:result['id'].toString())));}
    }catch(e){if(mounted)setState(()=>error=e.toString());}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Widget button(String label,VoidCallback fn)=>TextButton(onPressed:busy?null:fn,child:Text(label));
  @override
  Widget build(BuildContext context){
    final list=_rows(data is Map?data['items']:data);
    return Scaffold(appBar:AppBar(title:Text(section),actions:[IconButton(onPressed:busy?null:load,icon:const Icon(Icons.refresh))]),body:ListView(padding:const EdgeInsets.all(16),children:[
      if(busy)const LinearProgressIndicator(),
      if(error!=null)Text(error!,style:const TextStyle(color:Colors.red)),
      if(section=='Account'&&data is Map)...[
        Text((data['name']??'').toString(),style:const TextStyle(fontSize:24)),
        Text((data['email']??data['phone']??'').toString()),
        button('Edit profile',()=>form('Edit profile','/api/auth/profile','PUT',{'name':(data['name']??'').toString(),'phone':(data['phone']??'').toString(),'customer_type':(data['customer_type']??'retail').toString(),'profile_avatar':(data['profile_avatar']??'').toString()})),
        button('Upload profile photo',()async{try{await uploadPhoto(api,data as Map);await load();}catch(e){if(mounted)setState(()=>error=e.toString());}}),
        button('Change password',()=>form('Change password','/api/auth/password','PUT',{'current_password':'','new_password':''})),
        for(final s in ['Addresses','Orders','Notifications','Refunds','Wishlist','Cart']) ListTile(title:Text(s),trailing:const Icon(Icons.chevron_right),onTap:()=>open(s)),
      ],
      if(section=='Cart')...[
        for(final x in list) Card(child:ListTile(title:Text((x['product']?['name']??'Product').toString()),subtitle:Text('${_money(x['subtotal_paise'])} · Qty ${x['quantity']}${x['available']==true?'':' · Unavailable'}'),trailing:Wrap(children:[
          button('−',()=>mutate('/api/cart/${x['product']['id']}',x['quantity']==1?'DELETE':'PUT',x['quantity']==1?null:{'quantity':(x['quantity'] as num)-1})),
          button('+',()=>mutate('/api/cart/${x['product']['id']}/increment','POST',{'quantity':1})),
          button('Remove',()=>mutate('/api/cart/${x['product']['id']}','DELETE')),
        ]))),
        Text('Subtotal: '+_money(list.fold<num>(0,(a,x)=>a+(x['subtotal_paise'] as num? ?? 0)))),
        button('Eligible coupons',()=>inspect('Coupons','/api/checkout/coupons')),
        button('Saved addresses',()=>open('Addresses')),
        if(list.isNotEmpty||pendingCheckout!=null)FilledButton(onPressed:busy?null:checkout,child:Text(pendingCheckout==null?'Checkout':'Retry same order')),
      ],
      if(section=='Wishlist')for(final x in list)Card(child:ListTile(title:Text((x['Product']?['name']??x['product']?['name']??'Saved product').toString()),trailing:Wrap(children:[
        button('Add',()=>mutate('/api/cart/${x['ProductID']}/increment','POST',{'quantity':1})),
        button('Remove',()=>mutate('/api/wishlist/${x['ProductID']}','DELETE')),
      ]))),
      if(section=='Addresses')...[
        button('Add address',()=>form('New address','/api/addresses','POST',{'recipient':'','phone':'','line':'','city':'Wardha','postal_code':''})),
        for(final x in list)Card(child:ListTile(title:Text('#${x['id']} · ${x['Recipient']}'),subtitle:Text('${x['Line']}, ${x['City']} ${x['PostalCode']}'),trailing:Wrap(children:[
          button('Edit',()=>form('Edit address','/api/addresses/${x['id']}','PUT',{'recipient':x['Recipient'].toString(),'phone':x['Phone'].toString(),'line':x['Line'].toString(),'city':x['City'].toString(),'postal_code':x['PostalCode'].toString()})),
          button('Delete',()=>mutate('/api/addresses/${x['id']}','DELETE')),
        ]))),
      ],
      if(section=='Orders')for(final x in list)Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text('Order #${x['id']} · ${_money(x['TotalPaise'])}'),Text('${x['Status']} · ${x['payment_status']??''}'),
        Wrap(children:[
          button('Details',()=>inspect('Order details','/api/orders/${x['id']}')),
          button('Shipment',()=>inspect('Shipment','/api/orders/${x['id']}/shipment')),
          if(x['can_invoice']==true)button('Invoice',()=>inspect('Invoice','/api/orders/${x['id']}/invoice?format=design')),
          if(x['can_invoice']==true)button('Download invoice PDF',()async{try{await shareInvoice(api,x['id'] as int);}catch(e){if(mounted)setState(()=>error=e.toString());}}),
          button('Payment status',()=>Navigator.push(context,MaterialPageRoute<void>(builder:(_)=>PaymentPage(api:api,id:x['id'].toString())))),
          if(x['can_cancel']==true)button('Cancel order',()async{
            final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Cancel order?'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Keep order')),TextButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Cancel order'))]));
            if(yes==true&&mounted)await mutate('/api/orders/${x['id']}/cancel','POST');
          }),
        ]),
      ]))),
      if(section=='Orders'&&data is Map)Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[TextButton(onPressed:busy||orderPage<=1?null:(){orderPage--;load();},child:const Text('Previous')),Text('Page $orderPage'),TextButton(onPressed:busy||orderPage*20>=(data['total'] as num? ?? 0)?null:(){orderPage++;load();},child:const Text('Next'))]),
      if(section=='Notifications')...[
        button('Mark all read',()=>mutate('/api/notifications/read','POST')),
        for(final x in list)ListTile(title:Text((x['message']??x['Message']??'Notification').toString()),subtitle:Text((x['created_at']??'').toString()),onTap:()=>mutate('/api/notifications/${x['id']}/read','POST')),
      ],
      if(section=='Refunds')for(final x in list)Card(child:ListTile(title:Text('Refund #${x['id']} · ${_money(x['AmountPaise'])}'),subtitle:Text('Status: ${x['Status']} · Reference: ${x['Reference']??''}'))),
      if(section=='Refunds'&&!busy&&list.isEmpty)const Text('No refund records.'),
      if(!busy&&data!=null&&list.isEmpty&&section!='Account'&&section!='Refunds')const Text('No records.'),
    ]));
  }
}
).hasMatch(v['phone'].toString().trim()))throw Exception('Enter a valid pickup mobile number.');
        if(v['method']=='upi'&&options['upi_available']!=true)throw Exception('UPI unavailable.');
                final coupon=v['coupon'].toString().trim().isNotEmpty?await api.request('/api/checkout/coupon',method:'POST',body:{'code':v['coupon']}) as Map:{};
        Map quote={};
        if(v['fulfillment']=='delivery'){
          final a=addresses.firstWhere((a)=>a['id']==addressId);
          quote=await api.request('/api/delivery/${Uri.encodeComponent((a['postal_code']??a['PostalCode']).toString())}?${Uri(queryParameters:{'city':(a['city']??a['City']).toString()}).query}') as Map;
        }
        final subtotal=_rows(data is Map?data['items']:null).fold<num>(0,(a,x)=>a+(x['subtotal_paise'] as num? ?? 0));
        if(v['fulfillment']=='delivery'&&(quote['serviceable']!=true||subtotal<(quote['minimum_order_paise'] as num? ?? 0)||quote['charge_paise'] is! num))throw Exception('Delivery unavailable or minimum order not met.');
        final fee=v['fulfillment']=='pickup'||((quote['free_delivery_above_paise'] as num? ?? 0)>0&&subtotal>=(quote['free_delivery_above_paise'] as num))?0:quote['charge_paise'] as num;
        final discount=checkoutDiscount(subtotal,coupon);
        final total=subtotal-discount+fee;
        if(!mounted)return;
        final confirm=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Confirm order'),content:Text('Place order using ${v['method']} and ${v['fulfillment']}? Subtotal: ${_money(subtotal)}. Coupon discount: ${_money(discount)}. Delivery: ${_money(fee)}. Total: ${_money(total)}. Server recalculates at placement.'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Place order'))]));
        if(confirm!=true||!mounted)return;
        final random=Random.secure();
        checkoutKey=List.generate(16,(_)=>random.nextInt(256).toRadixString(16).padLeft(2,'0')).join();
        pendingCheckout={...v,'address_id':addressId??0,'idempotency_key':checkoutKey};
        await storage.write(key:retrySlot!,value:jsonEncode(pendingCheckout));
      }
      final result=await api.request('/api/checkout',method:'POST',body:pendingCheckout) as Map;
      await storage.delete(key:retrySlot!);
      pendingCheckout=null;checkoutKey=null;
      if(!mounted)return;
      await load();
      if(mounted){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Order #${result['id']} · ${_money(result['TotalPaise'])}')));Navigator.push(context,MaterialPageRoute<void>(builder:(_)=>PaymentPage(api:api,id:result['id'].toString())));}
    }catch(e){if(mounted)setState(()=>error=e.toString());}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Widget button(String label,VoidCallback fn)=>TextButton(onPressed:busy?null:fn,child:Text(label));
  @override
  Widget build(BuildContext context){
    final list=_rows(data is Map?data['items']:data);
    return Scaffold(appBar:AppBar(title:Text(section),actions:[IconButton(onPressed:busy?null:load,icon:const Icon(Icons.refresh))]),body:ListView(padding:const EdgeInsets.all(16),children:[
      if(busy)const LinearProgressIndicator(),
      if(error!=null)Text(error!,style:const TextStyle(color:Colors.red)),
      if(section=='Account'&&data is Map)...[
        Text((data['name']??'').toString(),style:const TextStyle(fontSize:24)),
        Text((data['email']??data['phone']??'').toString()),
        button('Edit profile',()=>form('Edit profile','/api/auth/profile','PUT',{'name':(data['name']??'').toString(),'phone':(data['phone']??'').toString(),'customer_type':(data['customer_type']??'retail').toString(),'profile_avatar':(data['profile_avatar']??'').toString()})),
        button('Upload profile photo',()async{try{await uploadPhoto(api,data as Map);await load();}catch(e){if(mounted)setState(()=>error=e.toString());}}),
        button('Change password',()=>form('Change password','/api/auth/password','PUT',{'current_password':'','new_password':''})),
        for(final s in ['Addresses','Orders','Notifications','Refunds','Wishlist','Cart']) ListTile(title:Text(s),trailing:const Icon(Icons.chevron_right),onTap:()=>open(s)),
      ],
      if(section=='Cart')...[
        for(final x in list) Card(child:ListTile(title:Text((x['product']?['name']??'Product').toString()),subtitle:Text('${_money(x['subtotal_paise'])} · Qty ${x['quantity']}'),trailing:Wrap(children:[
          button('−',()=>mutate('/api/cart/${x['product']['id']}',x['quantity']==1?'DELETE':'PUT',x['quantity']==1?null:{'quantity':(x['quantity'] as num)-1})),
          button('+',()=>mutate('/api/cart/${x['product']['id']}/increment','POST',{'quantity':1})),
          button('Remove',()=>mutate('/api/cart/${x['product']['id']}','DELETE')),
        ]))),
        Text('Subtotal: '+_money(list.fold<num>(0,(a,x)=>a+(x['subtotal_paise'] as num? ?? 0)))),
        button('Eligible coupons',()=>inspect('Coupons','/api/checkout/coupons')),
        button('Saved addresses',()=>open('Addresses')),
        if(list.isNotEmpty||pendingCheckout!=null)FilledButton(onPressed:busy?null:checkout,child:Text(pendingCheckout==null?'Checkout':'Retry same order')),
      ],
      if(section=='Wishlist')for(final x in list)Card(child:ListTile(title:Text((x['Product']?['name']??x['product']?['name']??'Saved product').toString()),trailing:Wrap(children:[
        button('Add',()=>mutate('/api/cart/${x['ProductID']}/increment','POST',{'quantity':1})),
        button('Remove',()=>mutate('/api/wishlist/${x['ProductID']}','DELETE')),
      ]))),
      if(section=='Addresses')...[
        button('Add address',()=>form('New address','/api/addresses','POST',{'recipient':'','phone':'','line':'','city':'Wardha','postal_code':''})),
        for(final x in list)Card(child:ListTile(title:Text('#${x['id']} · ${x['Recipient']}'),subtitle:Text('${x['Line']}, ${x['City']} ${x['PostalCode']}'),trailing:Wrap(children:[
          button('Edit',()=>form('Edit address','/api/addresses/${x['id']}','PUT',{'recipient':x['Recipient'].toString(),'phone':x['Phone'].toString(),'line':x['Line'].toString(),'city':x['City'].toString(),'postal_code':x['PostalCode'].toString()})),
          button('Delete',()=>mutate('/api/addresses/${x['id']}','DELETE')),
        ]))),
      ],
      if(section=='Orders')for(final x in list)Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text('Order #${x['id']} · ${_money(x['TotalPaise'])}'),Text('${x['Status']} · ${x['payment_status']??''}'),
        Wrap(children:[
          button('Details',()=>inspect('Order details','/api/orders/${x['id']}')),
          button('Shipment',()=>inspect('Shipment','/api/orders/${x['id']}/shipment')),
          button('Invoice',()=>inspect('Invoice','/api/orders/${x['id']}/invoice?format=design')),
          button('Download invoice PDF',()async{try{await shareInvoice(api,x['id'] as int);}catch(e){if(mounted)setState(()=>error=e.toString());}}),
          button('Payment status',()=>Navigator.push(context,MaterialPageRoute<void>(builder:(_)=>PaymentPage(api:api,id:x['id'].toString())))),
          if(['pending','confirmed','packed'].contains(x['Status']))button('Cancel order',()async{
            final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Cancel order?'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Keep order')),TextButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Cancel order'))]));
            if(yes==true&&mounted)await mutate('/api/orders/${x['id']}/cancel','POST');
          }),
        ]),
      ]))),
      if(section=='Notifications')...[
        button('Mark all read',()=>mutate('/api/notifications/read','POST')),
        for(final x in list)ListTile(title:Text((x['message']??x['Message']??'Notification').toString()),subtitle:Text((x['created_at']??'').toString()),onTap:()=>mutate('/api/notifications/${x['id']}/read','POST')),
      ],
      if(section=='Refunds')for(final x in list)Card(child:ListTile(title:Text('Refund #${x['id']} · ${_money(x['AmountPaise'])}'),subtitle:Text('Status: ${x['Status']} · Reference: ${x['Reference']??''}'))),
      if(section=='Refunds'&&!busy&&list.isEmpty)const Text('No refund records.'),
      if(!busy&&data!=null&&list.isEmpty&&section!='Account'&&section!='Refunds')const Text('No records.'),
    ]));
  }
}
