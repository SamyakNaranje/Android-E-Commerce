import 'dart:async';
import 'package:flutter/material.dart';
import 'api.dart';
import 'customer.dart';

List<String> deliveryActions(Map order){
 final mine=order['mine']==true,packed=order['status']=='packed',shipped=order['status']=='shipped';
 if(!mine)return packed&&order['unassigned']==true?['accept']:[];
 if(packed)return order['assignment_pending']==true?['accept']:['dispatch'];
 return [if(shipped&&order['can_mark_payment']==true)'cash',if(shipped&&(order['payment_status']=='paid'||order['amount_paise']==0))'delivered'];
}
class DeliveryHome extends StatefulWidget{
 const DeliveryHome({super.key,required this.api,required this.onLogout});
 final BeautyApi api;
 final Future<void> Function() onLogout;
 @override State<DeliveryHome> createState()=>_DeliveryHomeState();
}
class _DeliveryHomeState extends State<DeliveryHome> with WidgetsBindingObserver{
 List<Map> orders=[];int page=1,total=0;bool loading=false,changing=false,active=true,expired=false;String? error;Timer? timer;
 @override void initState(){super.initState();WidgetsBinding.instance.addObserver(this);refresh();timer=Timer.periodic(const Duration(seconds:5),(_){if(active&&!changing&&!expired&&ModalRoute.of(context)?.isCurrent==true)refresh();});}
 @override void didChangeAppLifecycleState(AppLifecycleState state){active=state==AppLifecycleState.resumed;if(active&&!expired)refresh();}
 @override void dispose(){timer?.cancel();WidgetsBinding.instance.removeObserver(this);super.dispose();}
 Future<void> refresh() async{
 if(!mounted||loading||changing||expired)return;
 setState(()=>loading=true);
 try{
 var result=await widget.api.request('/api/delivery-executive/orders?page=$page') as Map;
 if(!mounted)return;
 final count=(result['total'] as num).toInt();
 final last=count==0?1:(count/10).ceil();
 if(page>last){page=last;result=await widget.api.request('/api/delivery-executive/orders?page=$page') as Map;}
 if(mounted)setState((){orders=(result['items'] as List).whereType<Map>().toList();total=(result['total'] as num).toInt();error=null;});
 }catch(e){if(mounted)setState((){error=e.toString();if(e is ApiException&&e.status==401){expired=true;orders=[];}});}
 finally{if(mounted)setState(()=>loading=false);}
 }
 String money(dynamic paise)=>'₹'+((paise as num? ?? 0)/100).toStringAsFixed(2);
 Future<void> act(Map order,String action) async{
 if(changing||expired)return;
 setState(()=>changing=true);
 try{
 final label=switch(action){'cash'=>'Confirm actual receipt of ${money(order['amount_paise'])} in cash?', 'delivered'=>'Confirm delivery of order #${order['id']}?', 'dispatch'=>'Confirm dispatch?',_=>'Accept this delivery order?'};
 final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:Text(label),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Confirm'))]));
 if(yes!=true||!mounted)return;
 final path='/api/delivery-executive/orders/${order['id']}';
 final suffix=switch(action){'accept'=>'accept','cash'=>'cash-payment',_=>'status'};
 await widget.api.request('$path/$suffix',method:'PUT',body:action=='dispatch'?{'status':'shipped'}:action=='delivered'?{'status':'delivered'}:null);
 if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Order updated')));
 }catch(e){if(mounted){setState(()=>error=e.toString());ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}}
 finally{if(mounted){setState(()=>changing=false);await refresh();}}
 }
 Future<void> password() async{
 final v=await editFields(context,'Change password',{'current_password':'','new_password':''});if(v==null||!mounted)return;
 try{await widget.api.request('/api/auth/password',method:'PUT',body:v);if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Password updated')));}catch(e){if(mounted)setState(()=>error=e.toString());}
 }
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Beauty Hub · Delivery'),actions:[IconButton(onPressed:changing?null:password,icon:const Icon(Icons.lock_outline),tooltip:'Change password'),IconButton(onPressed:changing?null:widget.onLogout,icon:const Icon(Icons.logout),tooltip:'Logout')]),body:RefreshIndicator(onRefresh:refresh,child:ListView(physics:const AlwaysScrollableScrollPhysics(),padding:const EdgeInsets.all(16),children:[
 const Text('Open delivery orders',style:TextStyle(fontSize:24,fontWeight:FontWeight.bold)),
 Text('$total open orders · Refreshes every 5 seconds'),
 if(loading)const LinearProgressIndicator(),
 if(error!=null)Text(error!,style:const TextStyle(color:Colors.red)),
 if(expired)FilledButton(onPressed:widget.onLogout,child:const Text('Sign in again')),
 if(orders.isEmpty&&!loading)const Text('No open delivery orders'),
 for(final o in orders)Card(child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
 Text('Order #${o['id']}',style:const TextStyle(fontSize:20,fontWeight:FontWeight.bold)),
 Text('Status: ${o['status']}'),
 if(o['mine']==true&&o['delivery_address']!=null)Text(o['delivery_address'].toString()),
 if(o['mine']==true&&o['assignment_pending']==true)const Text('Assigned to you · Please accept'),
 if(o['mine']!=true)Text(o['unassigned']==true?'Unassigned order':'Assigned to another executive'),
 Text(o['payment_status']=='paid'?'Payment done':o['mine']==true&&o['cash_due']==true?(o['status']=='shipped'&&o['can_mark_payment']!=true?'Payment pending · Admin review':'Cash to collect: ${money(o['amount_paise'])}'):'Payment: ${o['payment_status']}'),
 Wrap(spacing:8,children:[for(final a in deliveryActions(o))FilledButton(onPressed:changing||loading||expired?null:()=>act(o,a),child:Text(switch(a){'accept'=>'Accept order','dispatch'=>'Mark dispatched','cash'=>'Mark payment done',_=>'Mark delivered'}))]),
 ]))),
 Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[TextButton(onPressed:page>1&&!loading&&!changing&&!expired?(){page--;refresh();}:null,child:const Text('Previous')),Text('Page $page'),TextButton(onPressed:page*10<total&&!loading&&!changing&&!expired?(){page++;refresh();}:null,child:const Text('Next'))]),
 ])));
}
