import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'api.dart';
import 'customer.dart';

Future<String?> pickProductPhoto() async {
 final file=await ImagePicker().pickImage(source:ImageSource.gallery,maxWidth:1200,maxHeight:1200,imageQuality:75);
 if(file==null)return null;
 final bytes=await file.readAsBytes();
 if(bytes.length<3||bytes[0]!=255||bytes[1]!=216||bytes.length>550000)throw Exception('Choose a JPEG image under 550 KB.');
 return 'data:image/jpeg;base64,${base64Encode(bytes)}';
}
Future<void> exportCsv(BeautyApi api,String report,int days) async {
 final bytes=await api.adminCsv(report,days:days);
 final dir=await getTemporaryDirectory();
 final file=await File('${dir.path}/beauty-hub-$report.csv').writeAsBytes(bytes);
 await Share.shareXFiles([XFile(file.path,mimeType:'text/csv')]);
}
Future<void> showCustomerPhoto(BuildContext context,BeautyApi api,String id) async {
 try{
 final data=await api.request('/api/admin/customers/$id/photo') as Map;
 final photo=data['photo'];
 if(!context.mounted)return;
 Widget image=const Text('No profile photo');
 if(photo is String&&photo.startsWith('data:image/jpeg;base64,')){image=Image.memory(base64Decode(photo.substring(23)),errorBuilder:(_,e,s)=>const Text('Photo unavailable'));}
 await showDialog<void>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Customer photo'),content:image,actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close'))]));
 }catch(e){if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}
}
class ProductImages extends StatefulWidget{
 const ProductImages({super.key,required this.api,required this.id});
 final BeautyApi api;final String id;
 @override State<ProductImages> createState()=>_ProductImagesState();
}
class _ProductImagesState extends State<ProductImages>{
 List images=[];String? error;bool busy=false;
 String get path=>'/api/admin/products/${widget.id}/images';
 @override void initState(){super.initState();load();}
 Future<void> load() async{try{final r=await widget.api.request('/api/products/${widget.id}') as Map;if(mounted)setState(()=>images=r['images'] as List? ?? []);}catch(e){if(mounted)setState(()=>error=e.toString());}}
 Future<void> update(String method,String route,[Map<String,dynamic>? body]) async{if(busy)return;setState(()=>busy=true);try{await widget.api.request(route,method:method,body:body);await load();}catch(e){if(mounted)setState(()=>error=e.toString());}finally{if(mounted)setState(()=>busy=false);}}
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Product gallery')),body:ListView(padding:const EdgeInsets.all(16),children:[
 if(error!=null)Text(error!),
 FilledButton(onPressed:busy?null:()async{final v=await editFields(context,'Add gallery image',{'url':''});if(v==null||!mounted)return;final u=Uri.tryParse(v['url'].toString());if(u==null||u.scheme!='https'||u.host.isEmpty||u.userInfo.isNotEmpty){setState(()=>error='HTTPS image URL required');return;}await update('POST',path,v);},child:const Text('Add HTTPS image')),
 for(final r in images)Card(child:Column(children:[
 if((r['URL']??'').toString().startsWith('https://'))Image.network(r['URL'].toString(),height:140,errorBuilder:(_,e,s)=>const Icon(Icons.broken_image)),
 TextButton(onPressed:busy?null:()async{final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Remove image?'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),TextButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Remove'))]));if(yes==true&&mounted)await update('DELETE','$path/${r['id']??r['ID']}');},child:const Text('Remove image')),
 ])),
 ]));
}
class DashboardMetrics extends StatelessWidget{
 const DashboardMetrics({super.key,required this.data});final Map data;
 @override Widget build(BuildContext context)=>Column(children:[
 Wrap(spacing:8,runSpacing:8,children:[for(final k in ['orders_today','customers','pending_orders','pending_payments','low_stock','out_of_stock','expired_products','expiring_within_30_days','net_receipts_paise','gross_margin_costed_orders_paise'])SizedBox(width:150,child:Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(children:[Text(k.replaceAll('_',' ')),Text(k.endsWith('_paise')?'₹${((data[k] as num? ?? 0)/100).toStringAsFixed(2)}':'${data[k]??0}',style:const TextStyle(fontSize:22,fontWeight:FontWeight.bold))]))))]),
 const SizedBox(height:12),const Text('Inventory alerts'),
 for(final k in ['low_stock','out_of_stock','expired_products'])ListTile(title:Text(k.replaceAll('_',' ')),subtitle:LinearProgressIndicator(value:(data[k] as num? ?? 0)/math.max(1,['low_stock','out_of_stock','expired_products'].fold<num>(0,(a,b)=>a+(data[b] as num? ?? 0)))),trailing:Text('${data[k]??0}')),
 ]);
}
class SalesBars extends StatelessWidget{
 const SalesBars({super.key,required this.rows});final List<Map> rows;
 @override Widget build(BuildContext context){
 final max=rows.fold<num>(1,(a,r)=>math.max(a,r['gross_paise'] as num? ?? 0));
 return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('Daily gross sales'),for(final r in rows)Padding(padding:const EdgeInsets.symmetric(vertical:3),child:Row(children:[SizedBox(width:90,child:Text('${r['day']}')),Expanded(child:LinearProgressIndicator(value:((r['gross_paise'] as num? ?? 0)/max).clamp(0.0,1.0).toDouble())),SizedBox(width:90,child:Text('₹${((r['gross_paise'] as num? ?? 0)/100).toStringAsFixed(2)}',textAlign:TextAlign.end))]))]);
 }
}
