import 'dart:convert';
import 'package:flutter/material.dart';
import 'api.dart';
import 'customer.dart';
import 'customer_extras.dart';
import 'guest_cart.dart';

const _berry = Color(0xff762941);
const _paper = Color(0xfffffbf9);
const _pink = Color(0xfff9e8e7);
const _line = Color(0xffedddd9);
String money(dynamic value) => '₹'+((value is num ? value : 0)/100).toStringAsFixed(2);
List<Map<String,dynamic>> rows(dynamic value) => value is List ? value.whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList() : [];

class Storefront extends StatefulWidget {
  const Storefront({super.key, required this.api, required this.onAccount,this.guest=false});
  final bool guest;
  final BeautyApi api;
  final Future<void> Function() onAccount;
  @override
  State<Storefront> createState()=>_StorefrontState();
}
class _StorefrontState extends State<Storefront> {
  final search = TextEditingController();
  List<Map<String,dynamic>> products=[], categories=[], previews=[];
  String category='', sort='newest';
  Map<String,String> filters={};
  int page=1,total=0, generation=0;
  bool loading=true;
  String? error;
  int cartPulse=0;
  bool adding=false;
  @override
  void initState(){super.initState(); loadCategories(); refresh();}
  @override
  void dispose(){search.dispose();super.dispose();}
  Future<void> loadCategories() async {
    try {
      final result=await Future.wait([widget.api.request('/api/categories'),widget.api.request('/api/category-previews')]);
      if(mounted)setState((){categories=rows(result[0]);previews=rows(result[1]);});
    } catch (_) { /* Product listing remains usable. */ }
  }
  Future<void> refresh([int next=1]) async {
    final ticket=++generation;
    setState((){loading=true;error=null;});
    try {
      final query=Uri(queryParameters:{'page':'$next','page_size':'12','search':search.text.trim(),'sort':sort,...filters,if(category.isNotEmpty)'category_id':category}).query;
      final data=await widget.api.request('/api/products?$query') as Map;
      if(!mounted||ticket!=generation)return;
      setState((){products=rows(data['items']);total=(data['total'] as num?)?.toInt()??0;page=next;loading=false;});
    } catch(e){if(mounted&&ticket==generation)setState((){error=e.toString();loading=false;});}
  }
  Widget photo(dynamic raw,{BoxFit fit=BoxFit.contain}){
    final fallback=ColoredBox(color:_pink,child:Center(child:Icon(Icons.image_outlined,color:_berry)));
    if(raw is! String||raw.isEmpty)return fallback;
    if(raw.startsWith('data:image/jpeg;base64,')){
      try{return Image.memory(base64Decode(raw.substring(23)),fit:fit,errorBuilder:(_,e,s)=>fallback);}catch(_){return fallback;}
    }
    final uri=widget.api.origin.resolve(raw);
    if(uri.scheme!='https'||uri.userInfo.isNotEmpty)return fallback;
    return Image.network(uri.toString(),fit:fit,errorBuilder:(_,e,s)=>fallback);
  }
  Future<void> details(Map<String,dynamic> p) async {
    try {
      final data=await widget.api.request('/api/products/${p['id']}') as Map;
      if(!mounted)return;
      final product=Map<String,dynamic>.from(data['product'] as Map);
      final images=rows(data['images']);
      await showModalBottomSheet<void>(context:context,isScrollControlled:true,builder:(context)=>SafeArea(child:SingleChildScrollView(padding:const EdgeInsets.all(20),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        Text(product['name'].toString(),style:const TextStyle(fontFamily:'serif',fontSize:26,color:_berry)),
        SizedBox(height:220,child:photo(images.isEmpty?p['image']:images.first['URL'])),
        Text(money(product['price_paise']),style:const TextStyle(fontWeight:FontWeight.bold,fontSize:20)),
        Text(data['available']==true?'In stock':'Out of stock'),
        Text((product['description']??'').toString()),
        Text('Brand: ${product['brand']??''}'),
        Text('SKU: ${product['sku']??''}'),
        if(images.length>1)SizedBox(height:85,child:ListView(scrollDirection:Axis.horizontal,children:[for(final image in images)Padding(padding:const EdgeInsets.all(4),child:SizedBox(width:80,child:photo(image['URL'])))])),
        FilledButton(onPressed:data['available']==true?()=>addProduct(p):null,child:const Text('Add to cart')),
        if(!widget.guest)ReviewPanel(api:widget.api,id:p['id'].toString()),
      ]))));
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}
  }
  Future<void> action(String path,String method,[Map<String,dynamic>? body]) async {
    try {await widget.api.request(path,method:method,body:body);
      if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Updated successfully')));
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}
  }
  void openSection(String section){
    if(widget.guest){if(section=='Cart'){Navigator.push(context,MaterialPageRoute<void>(builder:(_)=>GuestCartPage(cart:GuestCart(widget.api),onLogin:()async{Navigator.pop(context);await widget.onAccount();})));}else{widget.onAccount();}return;}
    Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>CustomerPage(api:widget.api,section:section)));
  }
  Future<void> addProduct(Map<String,dynamic> p) async {
    if(adding)return;
    adding=true;
    try{
      if(widget.guest){await GuestCart(widget.api).add(p);}
      else{await widget.api.request('/api/cart/${p['id']}/increment',method:'POST',body:{'quantity':1});}
      if(mounted){setState(()=>cartPulse++);ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Added to cart')));}
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}
    finally{adding=false;}
  }
  Widget heading(String s)=>Padding(padding:const EdgeInsets.symmetric(vertical:12),child:Text(s,style:const TextStyle(fontFamily:'serif',fontSize:26,color:_berry)));
  Widget card(Map<String,dynamic> p)=>Card(color:Colors.white,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(12),side:const BorderSide(color:_line)),child:InkWell(onTap:()=>details(p),child:Padding(padding:const EdgeInsets.all(9),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Expanded(child:SizedBox(width:double.infinity,child:photo(p['image']))),
    Text((p['category'] is Map?p['category']['name']??'':'').toString(),maxLines:1,style:const TextStyle(color:_berry,fontSize:11)),
    Text(p['name'].toString(),maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(fontWeight:FontWeight.w600)),
    Text(money(p['price_paise']),style:const TextStyle(fontWeight:FontWeight.bold,color:_berry)),
    if((p['mrp_paise'] as num? ?? 0)>(p['price_paise'] as num? ?? 0)) ...[
      Text(money(p['mrp_paise']),style:const TextStyle(decoration:TextDecoration.lineThrough)),
      Text('Save '+money((p['mrp_paise'] as num)-(p['price_paise'] as num)),style:const TextStyle(fontSize:11)),
    ],
    Text(p['available']==true?'In stock':'Out of stock',style:const TextStyle(fontSize:11)),
        Row(children:[
      Expanded(child:TextButton(onPressed:p['available']==true?()=>addProduct(p):null,child:const Text('Add to cart'))),
      IconButton(onPressed:()=>widget.guest?openSection('Account'):action('/api/wishlist/${p['id']}','PUT'),icon:const Icon(Icons.favorite_border),tooltip:'Save to wishlist'),
    ]),
  ]))));
  @override
  Widget build(BuildContext context)=>Scaffold(backgroundColor:_paper,appBar:AppBar(backgroundColor:const Color(0xfff6c9d8),title:const Text('Beauty Hub',style:TextStyle(fontFamily:'serif',color:_berry)),actions:[IconButton(onPressed:widget.onAccount,icon:const Icon(Icons.logout),tooltip:'Log out')]),bottomNavigationBar:NavigationBar(selectedIndex:0,onDestinationSelected:(i){if(i>0)openSection(['Shop','Cart','Wishlist','Account'][i]);},destinations:[const NavigationDestination(icon:Icon(Icons.storefront),label:'Shop'),NavigationDestination(icon:TweenAnimationBuilder<double>(key:ValueKey(cartPulse),tween:Tween(begin:cartPulse==0?1:1.35,end:1),duration:MediaQuery.of(context).disableAnimations?Duration.zero:const Duration(milliseconds:350),builder:(_,scale,child)=>Transform.scale(scale:scale,child:child),child:const Icon(Icons.shopping_bag_outlined)),label:'Cart'),const NavigationDestination(icon:Icon(Icons.favorite_border),label:'Wishlist'),const NavigationDestination(icon:Icon(Icons.person_outline),label:'Account')]),body:RefreshIndicator(onRefresh:()=>refresh(),child:ListView(padding:const EdgeInsets.all(12),children:[
    const Text('Beauty is personal. Confidence makes it yours.',textAlign:TextAlign.center,style:TextStyle(color:_berry,fontSize:12)),
    const SizedBox(height:10),
    TextField(controller:search,maxLength:200,textInputAction:TextInputAction.search,onSubmitted:(_)=>refresh(),decoration:InputDecoration(hintText:'Search Beauty Hub',counterText:'',suffixIcon:IconButton(onPressed:()=>refresh(),icon:const Icon(Icons.search)))),
    const SizedBox(height:12),
    ClipRRect(borderRadius:BorderRadius.circular(18),child:SizedBox(height:200,child:Stack(fit:StackFit.expand,children:[
      photo('/assets/shop-hero.jpg',fit:BoxFit.cover),
      const DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(colors:[_pink,Color(0xE6f9e8e7),Color(0x00f9e8e7)],stops:[0,.5,1]))),
      const Padding(padding:EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisAlignment:MainAxisAlignment.center,children:[
        Text('BEAUTY · JEWELLERY · BAGS',style:TextStyle(color:_berry,fontSize:11,fontWeight:FontWeight.bold)),
        Text('Little things.\nLovely finds.',style:TextStyle(fontFamily:'serif',fontSize:30,color:_berry)),
        Text('Your local boutique in Wardha'),
      ])),
    ]))),
    const Padding(padding:EdgeInsets.symmetric(vertical:12),child:Text('Wardha delivery  ·  Free shop pickup  ·  UPI or cash',textAlign:TextAlign.center)),
    heading('Shop by category'),
    SizedBox(height:112,child:ListView(scrollDirection:Axis.horizontal,children:[
      for(final c in categories) Padding(padding:const EdgeInsets.only(right:8),child:InkWell(onTap:(){category=c['id'].toString();refresh();},child:Container(width:100,decoration:BoxDecoration(color:Colors.white,border:Border.all(color:category==c['id'].toString()?_berry:_line),borderRadius:BorderRadius.circular(12)),padding:const EdgeInsets.all(6),child:Column(children:[
        Expanded(child:photo(previews.where((p)=>p['category_id']==c['id']).firstOrNull?['image'])),
        Text(c['name'].toString(),maxLines:2,textAlign:TextAlign.center),
      ])))),
    ])),
    heading('Shop the collection'),
    OutlinedButton.icon(onPressed:() async {final v=await editFields(context,'Advanced filters',{'brand':filters['brand']??'','min_rating':filters['min_rating']??'','in_stock':filters['in_stock']??'','min_price_rupees':'','max_price_rupees':''});if(v==null||!mounted)return;final lo=double.tryParse(v['min_price_rupees'].toString()),hi=double.tryParse(v['max_price_rupees'].toString());if((lo!=null&&(!lo.isFinite||lo<0))||(hi!=null&&(!hi.isFinite||hi<0))||(lo!=null&&hi!=null&&lo>hi)){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Invalid price range')));return;}filters={for(final k in ['brand','min_rating','in_stock'])if(v[k].toString().isNotEmpty)k:v[k].toString(),if(lo!=null)'min_price':(lo*100).round().toString(),if(hi!=null)'max_price':(hi*100).round().toString()};refresh();},icon:const Icon(Icons.tune),label:const Text('Filters')),
    Wrap(spacing:8,children:[ActionChip(label:const Text('All products'),onPressed:(){category='';refresh();}),DropdownButton<String>(value:sort,items:const [DropdownMenuItem(value:'newest',child:Text('Newest')),DropdownMenuItem(value:'price_asc',child:Text('Price: low to high')),DropdownMenuItem(value:'price_desc',child:Text('Price: high to low')),DropdownMenuItem(value:'rating',child:Text('Highest rated')),DropdownMenuItem(value:'popularity',child:Text('Popularity')),DropdownMenuItem(value:'name',child:Text('Name A–Z'))],onChanged:(v){if(v!=null){sort=v;refresh();}})]),
    if(loading)const Center(child:CircularProgressIndicator()) else if(error!=null)Column(children:[Text(error!),TextButton(onPressed:()=>refresh(),child:const Text('Retry'))]) else ...[
      Text('$total products'),
      if(products.isEmpty)const Text('No products match. Try another search or category.'),
      GridView.builder(shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),itemCount:products.length,gridDelegate:SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent:MediaQuery.sizeOf(context).width<360?340:240,mainAxisExtent:340*MediaQuery.textScalerOf(context).scale(1).clamp(1.0,1.6).toDouble(),crossAxisSpacing:6,mainAxisSpacing:6),itemBuilder:(_,i)=>card(products[i])),
      Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[TextButton(onPressed:page>1?()=>refresh(page-1):null,child:const Text('Previous')),Text('Page $page'),TextButton(onPressed:page*12<total?()=>refresh(page+1):null,child:const Text('Next'))]),
    ],
    const Center(child:Text('Beauty Hub · Wardha, Maharashtra')),
  ])));
}
