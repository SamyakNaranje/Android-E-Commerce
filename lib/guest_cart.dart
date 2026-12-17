import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'api.dart';

class GuestCart {
  GuestCart(this.api);
  final BeautyApi api;
  final storage=const FlutterSecureStorage();
  String get key=>'guest-cart:${api.origin.origin}';
  Future<List<Map<String,dynamic>>> read() async {
    final raw=await storage.read(key:key);
    return raw==null?[]:(jsonDecode(raw) as List).map((e)=>Map<String,dynamic>.from(e as Map)).toList();
  }
  Future<void> save(List<Map<String,dynamic>> rows)=>storage.write(key:key,value:jsonEncode(rows));
  Future<void> add(Map<String,dynamic> product) async {
    final rows=await read();
    final id=product['id'].toString();
    final i=rows.indexWhere((r)=>r['id']==id);
    if(i<0){rows.add({'id':id,'name':product['name'],'price':product['price_paise'],'quantity':1});}
    else{if(rows[i]['owner']!=null)throw Exception('Finish pending cart merge before editing this item.');rows[i]['quantity']=(rows[i]['quantity'] as int)+1;}
    await save(rows);
  }
  Future<void> change(String id,int delta) async {
    final rows=await read();
    final i=rows.indexWhere((r)=>r['id']==id);
    if(i<0)return;
    if(rows[i]['owner']!=null)throw Exception('Finish pending cart merge before editing this item.');
    final q=(rows[i]['quantity'] as int)+delta;
    if(q<=0)rows.removeAt(i);else{rows[i]['quantity']=q;}
    await save(rows);
  }
  Future<void> merge(String owner) async {
    if(owner=='null'||owner.isEmpty)throw Exception('Account ID unavailable.');
    final rows=await read();
    while(rows.isNotEmpty){
      final row=rows.first;
      if(row['owner']!=null&&row['owner']!=owner)throw Exception('Pending guest cart belongs to another account.');
      if(row['target']==null){
        final cart=await api.request('/api/cart') as Map;
        final items=cart['items'] as List;
        int previous=0;
        for(final item in items){if(item['product']['id'].toString()==row['id'])previous=(item['quantity'] as num).toInt();}
        row['owner']=owner;
        row['target']=previous+(row['quantity'] as int);
        await save(rows);
      }
      await api.request('/api/cart/${row['id']}',method:'PUT',body:{'quantity':row['target']});
      rows.removeAt(0);
      await save(rows);
    }
  }
}
class GuestCartPage extends StatefulWidget{
  const GuestCartPage({super.key,required this.cart,required this.onLogin});
  final GuestCart cart;
  final Future<void> Function() onLogin;
  @override State<GuestCartPage> createState()=>_GuestCartPageState();
}
class _GuestCartPageState extends State<GuestCartPage>{
  List<Map<String,dynamic>> rows=[];
  bool busy=false;
  String? error;
  @override void initState(){super.initState();load();}
  Future<void> load() async {try{final r=await widget.cart.read();if(mounted)setState(()=>rows=r);}catch(e){if(mounted)setState(()=>error=e.toString());}}
  Future<void> change(String id,int delta) async {if(busy)return;setState(()=>busy=true);try{await widget.cart.change(id,delta);await load();}catch(e){if(mounted)setState(()=>error=e.toString());}finally{if(mounted)setState(()=>busy=false);}}
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Guest cart')),body:ListView(padding:const EdgeInsets.all(16),children:[
    if(error!=null)Text(error!),
    if(rows.isEmpty)const Text('Your cart is empty'),
    for(final r in rows)Card(child:ListTile(title:Text(r['name'].toString()),subtitle:Text('Qty ${r['quantity']}'),trailing:Wrap(children:[IconButton(onPressed:busy?null:()=>change(r['id'].toString(),-1),icon:const Icon(Icons.remove)),IconButton(onPressed:busy?null:()=>change(r['id'].toString(),1),icon:const Icon(Icons.add))]))),
    Text('Estimated subtotal: ₹${(rows.fold<num>(0,(sum,r)=>sum+(r['price'] as num)*(r['quantity'] as num))/100).toStringAsFixed(2)}'),
    const Text('Prices and stock are confirmed after sign in.'),
    FilledButton(onPressed:busy?null:widget.onLogin,child:const Text('Sign in to checkout')),
  ]));
}
