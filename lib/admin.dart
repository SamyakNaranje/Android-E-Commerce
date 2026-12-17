import 'package:flutter/material.dart';
import 'api.dart';
import 'customer.dart';

const modules=<String,String>{
 'Dashboard':'dashboard','Inventory':'inventory','Orders':'orders','Customers':'customers','Payments':'payments','Refunds':'refunds','Reviews':'reviews','Coupons':'coupons','Delivery areas':'delivery-areas','Delivery executives':'delivery-executives','Sales report':'reports/sales','Profit margins':'reports/margins','Best sellers':'reports/best-sellers','Categories':'/api/categories',
};
class AdminHome extends StatelessWidget{
 const AdminHome({super.key,required this.api,required this.onLogout});
 final BeautyApi api;final Future<void> Function() onLogout;
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Beauty Hub · Admin'),actions:[IconButton(onPressed:onLogout,icon:const Icon(Icons.logout))]),body:GridView.count(padding:const EdgeInsets.all(16),crossAxisCount:2,childAspectRatio:1.5,children:[
 for(final e in modules.entries)Card(child:InkWell(onTap:()=>Navigator.push(context,MaterialPageRoute<void>(builder:(_)=>AdminModule(api:api,title:e.key,endpoint:e.value))),child:Center(child:Padding(padding:const EdgeInsets.all(8),child:Text(e.key,textAlign:TextAlign.center,style:const TextStyle(fontSize:17)))))),
 Card(child:InkWell(onTap:()=>Navigator.push(context,MaterialPageRoute<void>(builder:(_)=>AdminModule(api:api,title:'Administrators',endpoint:''))),child:const Center(child:Text('Create administrator')))),
 ]));
}
class AdminModule extends StatefulWidget{
 const AdminModule({super.key,required this.api,required this.title,required this.endpoint});
 final BeautyApi api;final String title,endpoint;
 @override State<AdminModule> createState()=>_AdminModuleState();
}
class _AdminModuleState extends State<AdminModule>{
 dynamic data;bool busy=false,inactive=false;String? error;int page=1;
 final search=TextEditingController();
 BeautyApi get api=>widget.api;
 String get title=>widget.title;
 String get path=>widget.endpoint.startsWith('/')?widget.endpoint:'/api/admin/${widget.endpoint}';
 @override void initState(){super.initState();load();}
 @override void dispose(){search.dispose();super.dispose();}
 Future<void> load() async {
 if(widget.endpoint.isEmpty)return;
 setState((){busy=true;error=null;});
 try{final query=Uri(queryParameters:{'page':'$page','page_size':'20','search':search.text.trim(),if(title=='Inventory')(inactive?'inactive_only':'active_only'):'true'}).query;final r=await api.request('$path?$query');if(mounted)setState(()=>data=r);}
 catch(e){if(mounted)setState(()=>error=e.toString());}finally{if(mounted)setState(()=>busy=false);}
 }
 String display(dynamic v)=>v is Map?v.entries.map((e)=>'${e.key}: ${display(e.value)}').join('\n'):v is List?v.map(display).join('\n\n'):v?.toString()??'';
 Future<void> inspect(String p) async {try{final r=await api.request(p);if(!mounted)return;await showDialog<void>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Details'),content:SingleChildScrollView(child:Text(display(r))),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close'))]));}catch(e){if(mounted)setState(()=>error=e.toString());}}
 Future<void> change(String p,String method,[Map<String,dynamic>? body]) async {
 if(busy)return;
 final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Confirm administrative change'),content:const Text('This updates the live store. Continue?'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Confirm'))]));
 if(yes!=true||!mounted||busy)return;
 setState(()=>busy=true);
 try{await api.request(p,method:method,body:body);await load();if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Saved')));}
 catch(e){if(mounted)setState(()=>error=e.toString());}finally{if(mounted)setState(()=>busy=false);}
 }
 Future<void> form(String label,String p,String method,Map<String,String> fields,{List<String> ints=const [],List<String> bools=const []}) async {
 final v=await editFields(context,label,fields);if(v==null||!mounted)return;
 try{for(final k in ints){v[k]=int.parse(v[k].toString());}for(final k in bools){if(!['true','false'].contains(v[k]))throw FormatException('Enter true or false for $k');v[k]=v[k]=='true';}await change(p,method,v);}catch(e){if(mounted)setState(()=>error=e.toString());}
 }
 void product([Map? row]){
 final r=row??{};final id=r['product_id']??r['id'];
 final fields=<String,String>{for(final k in ['name','sku','description','brand','barcode','expiry_date','category_id','price_paise','mrp_paise','purchase_price_paise','wholesale_price_paise','wholesale_min_quantity'])k:(r[k]??(k.endsWith('_paise')||k=='wholesale_min_quantity'?'0':'')).toString(),if(row==null)'quantity':'0'};
 form('Product · prices in paise',row==null?'/api/admin/products':'/api/admin/products/$id',row==null?'POST':'PUT',fields,ints:['category_id','price_paise','mrp_paise','purchase_price_paise','wholesale_price_paise','wholesale_min_quantity',if(row==null)'quantity']);
 }
 Widget btn(String label,VoidCallback f)=>TextButton(onPressed:busy?null:f,child:Text(label));
 List<Widget> actions(Map r){
 final id=r['id']??r['ID'];final pid=r['product_id']??id;final order=r['OrderID']??id;
 return [
 if(title=='Inventory')...[
 btn('Edit',()=>product(r)),btn('Adjust stock',()=>form('Stock adjustment','/api/admin/inventory/$pid/adjust','POST',{'delta':'','reason':''},ints:['delta'])),
 btn('History',()=>inspect('/api/admin/inventory/$pid/history')),
 btn(inactive?'Restore':'Deactivate',()=>change('/api/admin/products/$pid${inactive?'/activate':''}',inactive?'POST':'DELETE')),
 ],
 if(title=='Orders')...[
 btn('Details',()=>inspect('/api/admin/orders/$id')),
 btn('Status',()=>form('Order status','/api/admin/orders/$id/status','PUT',{'status':''})),
 btn('Assign executive',()=>form('Assign executive','/api/admin/orders/$id/delivery-executive','PUT',{'executive_id':''},ints:['executive_id'])),
 btn('Cash status',()=>form('Cash status','/api/admin/orders/$id/cash-payment','PUT',{'status':''})),
 ],
 if(title=='Payments'||title=='Orders')btn('Verify payment',()=>form('Verify against bank receipt','/api/admin/orders/$order/payment/verify','POST',{'decision':'','note':'','reference':'','payer_name':'','payer_upi_id':'','bank_name':'','upi_app':''})),
 if(title=='Customers')...[
 btn(r['active']==true?'Block':'Unblock',()=>change('/api/admin/customers/$id','PUT',{'active':r['active']!=true})),
 if(r['customer_type']=='wholesale')btn('Toggle wholesale approval',()=>change('/api/admin/customers/$id','PUT',{'wholesale_approved':r['wholesale_approved']!=true})),
 ],
 if(title=='Reviews')btn('Toggle visibility',()=>change('/api/admin/reviews/$id/moderation','PUT',{'hidden':r['hidden']!=true})),
 if(title=='Coupons')btn('Deactivate',()=>change('/api/admin/coupons/$id','DELETE')),
 if(title=='Delivery executives')btn('Remove',()=>change('/api/admin/delivery-executives/$id','DELETE')),
 if(title=='Categories')btn('Rename',()=>form('Category','/api/admin/categories/$id','PUT',{'name':(r['name']??'').toString()})),
 ];
 }
 @override Widget build(BuildContext context){
 final raw=data is Map?data['items']:data;final rows=raw is List?raw.whereType<Map>().toList():<Map>[];
 return Scaffold(appBar:AppBar(title:Text(title),actions:[IconButton(onPressed:busy?null:load,icon:const Icon(Icons.refresh))]),body:ListView(padding:const EdgeInsets.all(12),children:[
 if(busy)const LinearProgressIndicator(),if(error!=null)Text(error!,style:const TextStyle(color:Colors.red)),
 if(widget.endpoint.isNotEmpty)TextField(controller:search,onSubmitted:(_){page=1;load();},decoration:const InputDecoration(labelText:'Search')),
 if(title=='Inventory')...[
 btn('Add product',()=>product()),btn(inactive?'Show active':'Show inactive',(){inactive=!inactive;page=1;load();})],
 if(title=='Categories')btn('Add category',()=>form('Category','/api/admin/categories','POST',{'name':''})),
 if(title=='Coupons')btn('Create coupon',()=>form('Coupon','/api/admin/coupons','POST',{'code':'','discount_paise':'','minimum_subtotal_paise':'0','expires_at':''},ints:['discount_paise','minimum_subtotal_paise'])),
 if(title=='Delivery areas')btn('Add delivery area',()=>form('Delivery area','/api/admin/delivery-areas','POST',{'postal_code':'','charge_paise':'0','minimum_order_paise':'0','free_delivery_above_paise':'0','active':'true'},ints:['charge_paise','minimum_order_paise','free_delivery_above_paise'],bools:['active'])),
 if(title=='Delivery executives'||title=='Administrators')btn('Create account',()=>form('Staff account',title=='Administrators'?'/api/admin/administrators':'/api/admin/delivery-executives','POST',{'name':'','username':'','email':'','password':''})),
 for(final r in rows)Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text((r['name']??r['Name']??r['Code']??r['id']??r['ID']??'Record').toString(),style:const TextStyle(fontWeight:FontWeight.bold)),Text(display(r)),Wrap(children:actions(r))]))),
 if(data!=null&&raw is! List)Text(display(data)),
 if(data is Map&&data['total'] is num)Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[btn('Previous',(){if(page>1){page--;load();}}),Text('Page $page'),btn('Next',(){if(page*20<(data['total'] as num)){page++;load();}})]),
 ]));
 }
}
