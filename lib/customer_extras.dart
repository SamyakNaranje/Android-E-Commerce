import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'api.dart';

Future<void> uploadPhoto(BeautyApi api,Map user) async {
  final file=await ImagePicker().pickImage(source:ImageSource.gallery,maxWidth:640,maxHeight:640,imageQuality:70);
  if(file==null)return;
  final bytes=await file.readAsBytes();
  if(bytes.length>300*1024||bytes.length<3||bytes[0]!=255||bytes[1]!=216)throw Exception('Choose a JPEG photo under 300 KB.');
  await api.request('/api/auth/profile',method:'PUT',body:{'name':user['name'],'phone':user['phone']??'','photo':'data:image/jpeg;base64,${base64Encode(bytes)}'});
}
Future<void> shareInvoice(BeautyApi api,int id) async {
  final bytes=await api.invoicePdf(id);
  final dir=await getTemporaryDirectory();
  final file=await File('${dir.path}/Beauty-Hub-$id.pdf').writeAsBytes(bytes);
  await Share.shareXFiles([XFile(file.path,mimeType:'application/pdf')]);
}
class ReviewPanel extends StatefulWidget {
  const ReviewPanel({super.key,required this.api,required this.id});
  final BeautyApi api;final String id;
  @override State<ReviewPanel> createState()=>_ReviewPanelState();
}
class _ReviewPanelState extends State<ReviewPanel>{
  Map data={};String? error;int rating=5;bool busy=false;
  final comment=TextEditingController();
  @override void initState(){super.initState();load();}
  @override void dispose(){comment.dispose();super.dispose();}
  Future<void> load() async {try{final r=await widget.api.request('/api/products/${widget.id}/reviews') as Map;if(mounted)setState(()=>data=r);}catch(e){if(mounted)setState(()=>error=e.toString());}}
  Future<void> save(bool remove) async {if(busy)return;setState((){busy=true;error=null;});try{await widget.api.request('/api/products/${widget.id}/review',method:remove?'DELETE':'PUT',body:remove?null:{'rating':rating,'comment':comment.text});await load();}catch(e){if(mounted)setState(()=>error=e.toString());}finally{if(mounted)setState(()=>busy=false);}}
  @override Widget build(BuildContext context)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text('Reviews · ${data['average_rating']??0} / 5 (${data['total']??0})'),
    for(final r in (data['items'] as List? ?? [])) ListTile(title:Text('${r['rating']} / 5'),subtitle:Text('${r['comment']}')),
    DropdownButton<int>(value:rating,items:[for(var i=1;i<=5;i++)DropdownMenuItem(value:i,child:Text('$i stars'))],onChanged:(v){if(v!=null)setState(()=>rating=v);}),
    TextField(controller:comment,maxLength:2000,decoration:const InputDecoration(labelText:'Your review')),
    Wrap(children:[TextButton(onPressed:busy?null:()=>save(false),child:const Text('Save review')),TextButton(onPressed:busy?null:()=>save(true),child:const Text('Remove my review'))]),
    if(error!=null)Text(error!),
  ]);
}
Uri? validatedUpi(Map data,String orderId,DateTime now){
 final p=data['payment'];
 if(p is! Map||p['Method']!='upi'||p['Status']!='pending'||data['order_status']!='pending'||p['OrderID'].toString()!=orderId)return null;
 final deadline=DateTime.tryParse(data['pay_by']?.toString()??'');
 if(deadline==null||!now.isBefore(deadline))return null;
 final u=Uri.tryParse(data['upi_uri']?.toString()??'');
 if(u==null||u.scheme!='upi'||u.host!='pay'||u.userInfo.isNotEmpty||u.hasFragment||u.path.isNotEmpty||u.hasPort)return null;
 final q=u.queryParameters;
 if(u.queryParametersAll.values.any((v)=>v.length!=1))return null;
 final amount=p['AmountPaise'];
 if(amount is! int||amount<=0||q['am']!=(amount/100).toStringAsFixed(2)||q['cu']!='INR'||q['pa']!=data['upi_id']||!RegExp(r'^[A-Za-z0-9._-]+@[A-Za-z0-9._-]+$').hasMatch(q['pa']??'')||q['tn']!='Order $orderId')return null;
 return u;
}
bool validReference(String s)=>s.length>=6&&s.length<=100&&RegExp(r'^[A-Z0-9-]+$').hasMatch(s);
class PaymentPage extends StatefulWidget {
 const PaymentPage({super.key,required this.api,required this.id});
 final BeautyApi api;final String id;
 @override State<PaymentPage> createState()=>_PaymentPageState();
}
class _PaymentPageState extends State<PaymentPage> with WidgetsBindingObserver{
 Timer? timer;Map data={};bool busy=false,active=true,expiredSession=false,launching=false;String? error;
 final reference=TextEditingController();
 String get path=>'/api/orders/${widget.id}/payment';
 Map get payment=>data['payment'] is Map?data['payment'] as Map:{};
 String get status=>payment['Status']?.toString()??'';
 bool get terminal=>['paid','cancelled','refunded'].contains(status)||data['order_status']=='cancelled';
 @override void initState(){super.initState();WidgetsBinding.instance.addObserver(this);refresh();timer=Timer.periodic(const Duration(seconds:1),(_){if(!mounted||!active||ModalRoute.of(context)?.isCurrent!=true)return;setState((){});if(DateTime.now().second%5==0&&!terminal&&!expiredSession)refresh();});}
 @override void didChangeAppLifecycleState(AppLifecycleState state){active=state==AppLifecycleState.resumed;if(active)refresh();}
 @override void dispose(){timer?.cancel();WidgetsBinding.instance.removeObserver(this);reference.dispose();super.dispose();}
 Future<void> refresh() async {if(busy||!mounted||expiredSession)return;setState(()=>busy=true);try{final r=await widget.api.request(path) as Map;if(mounted)setState((){data=r;error=null;});}catch(e){if(mounted)setState((){error=e.toString();if(e is ApiException&&e.status==401){expiredSession=true;data={};}});}finally{if(mounted)setState(()=>busy=false);}}
 Future<void> submit() async {if(busy||expiredSession)return;final ref=reference.text.trim().toUpperCase();if(!validReference(ref)){setState(()=>error='Enter a valid 6–100 character UPI reference.');return;}if(validatedUpi(data,widget.id,DateTime.now())==null)return;setState(()=>busy=true);try{await widget.api.request('$path/reference',method:'POST',body:{'reference':ref});reference.clear();}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}finally{if(mounted)setState(()=>busy=false);}await refresh();}
 Future<void> pay() async {if(launching||busy||expiredSession)return;setState(()=>launching=true);try{await refresh();if(!mounted)return;final uri=validatedUpi(data,widget.id,DateTime.now());if(error!=null||uri==null)throw Exception('Payment unavailable. Check current status.');if(!await launchUrl(uri,mode:LaunchMode.externalApplication))throw Exception('No UPI app available. Use QR on another device.');}catch(e){if(mounted)setState(()=>error=e.toString());}finally{if(mounted)setState(()=>launching=false);}}
 @override Widget build(BuildContext context){
 final now=DateTime.now(),uri=validatedUpi(data,widget.id,now);
 final deadline=DateTime.tryParse(data['pay_by']?.toString()??'');
 final remaining=deadline?.difference(now).inSeconds??0;
 final receipt=payment['upi_transaction'];
 final cod=payment['Method']=='cod';
 return Scaffold(appBar:AppBar(title:Text('Payment · #${widget.id}')),body:ListView(padding:const EdgeInsets.all(20),children:[
 if(busy)const LinearProgressIndicator(),
 Text(status=='paid'?'Payment received':status=='submitted'?'Verification pending':terminal?'Payment window closed':cod?'Cash on delivery / pickup':remaining<=0&&deadline!=null?'Payment window expired':'Awaiting server confirmation',style:const TextStyle(fontSize:22)),
 if(payment.isNotEmpty)Text('₹${((payment['AmountPaise'] as num? ?? 0)/100).toStringAsFixed(2)}',style:const TextStyle(fontSize:28)),
 if(cod&&status!='paid')const Text('Pay the shop or delivery executive as applicable. No UPI transfer required.'),
 if(data['payment_message']!=null)Text(data['payment_message'].toString()),
 if(payment['Reference']?.toString().isNotEmpty==true)Text('Transaction reference: ${payment['Reference']}'),
 if(receipt is Map)for(final k in ['verified_at','verification_source','payer_name','payer_upi_id','bank_name','upi_app'])if(receipt[k]?.toString().isNotEmpty==true)Text('${k.replaceAll('_',' ')}: ${receipt[k]}'),
 if(uri!=null&&!expiredSession)...[
 Center(child:QrImageView(data:uri.toString(),size:220,backgroundColor:Colors.white)),
 Text('UPI ID: ${data['upi_id']}'),
 Text('Time remaining: ${remaining~/60}:${(remaining%60).toString().padLeft(2,'0')}'),
 FilledButton(onPressed:busy||launching?null:pay,child:const Text('Open UPI app')),
 const Text('Already paid? Do not pay again. Submit your transaction reference for verification.'),
 TextField(controller:reference,maxLength:100,decoration:const InputDecoration(labelText:'UPI transaction ID / UTR')),
 TextButton(onPressed:busy?null:submit,child:const Text('Submit reference')),
 ],
 if(status=='submitted')const Text('Reference received. Wait for verification; do not pay again.'),
 if((terminal&&status!='paid')||(deadline!=null&&remaining<=0&&status=='pending'))const Text('If you already paid, contact the shop with your order number and transaction reference.'),
 if(error!=null)Text(error!),
 if(!expiredSession)TextButton(onPressed:busy?null:refresh,child:const Text('Check payment status')),
 const Text('Only backend verification confirms payment. Never share your UPI PIN with the shop.'),
 ]));
 }
}
