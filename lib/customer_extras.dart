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
class PaymentPage extends StatefulWidget {
  const PaymentPage({super.key,required this.api,required this.id});
  final BeautyApi api;final String id;
  @override State<PaymentPage> createState()=>_PaymentPageState();
}
class _PaymentPageState extends State<PaymentPage> with WidgetsBindingObserver{
  Timer? timer;Map data={};bool busy=false,active=true;String? error;
  final reference=TextEditingController();
  String get path=>'/api/orders/${widget.id}/payment';
  String get status=>(data['payment']?['Status']??'').toString();
  @override void initState(){super.initState();WidgetsBinding.instance.addObserver(this);refresh();timer=Timer.periodic(const Duration(seconds:5),(_){if(active&&ModalRoute.of(context)?.isCurrent==true)refresh();});}
  @override void didChangeAppLifecycleState(AppLifecycleState state){active=state==AppLifecycleState.resumed;if(active)refresh();}
  @override void dispose(){timer?.cancel();WidgetsBinding.instance.removeObserver(this);reference.dispose();super.dispose();}
  Future<void> refresh() async {if(busy||!mounted||['paid','cancelled'].contains(status))return;busy=true;try{final r=await widget.api.request(path) as Map;if(mounted)setState((){data=r;error=null;});}catch(e){if(mounted)setState(()=>error=e.toString());}finally{busy=false;}}
  Future<void> submit() async {if(busy)return;busy=true;try{await widget.api.request('$path/reference',method:'POST',body:{'reference':reference.text.trim()});}catch(e){if(mounted)setState(()=>error=e.toString());return;}finally{busy=false;}await refresh();}
  @override Widget build(BuildContext context){
    final raw=data['upi_uri'];final uri=raw is String&&raw.startsWith('upi://pay?')?Uri.tryParse(raw):null;
    return Scaffold(appBar:AppBar(title:Text('Payment · #${widget.id}')),body:ListView(padding:const EdgeInsets.all(20),children:[
      Text(status=='paid'?'Payment received':status=='submitted'?'Verification pending':status=='cancelled'?'Payment window closed':'Awaiting server confirmation',style:const TextStyle(fontSize:22)),
      if(data['payment'] is Map)Text('₹${((data['payment']['AmountPaise'] as num? ?? 0)/100).toStringAsFixed(2)}'),
      if(uri!=null&&status!='paid'&&status!='cancelled')...[
        Center(child:QrImageView(data:uri.toString(),size:220,backgroundColor:Colors.white)),
        Text('UPI ID: ${data['upi_id']??''}'),
        Text('Pay by: ${data['pay_by']??''}'),
        FilledButton(onPressed:()async{try{if(!await launchUrl(uri,mode:LaunchMode.externalApplication))throw Exception('No UPI app available');}catch(e){if(mounted)setState(()=>error=e.toString());}},child:const Text('Open UPI app')),
        TextField(controller:reference,maxLength:100,decoration:const InputDecoration(labelText:'UPI transaction ID / UTR')),
        TextButton(onPressed:submit,child:const Text('Submit reference')),
      ],
      if(error!=null)Text(error!),
      TextButton(onPressed:refresh,child:const Text('Check payment status')),
      const Text('Only backend verification confirms payment.'),
    ]));
  }
}
