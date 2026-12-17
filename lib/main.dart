import 'dart:async';
import 'package:flutter/material.dart';
import 'api.dart';
import 'storefront.dart';
import 'customer.dart';
import 'guest_cart.dart';
import 'admin.dart';
import 'delivery.dart';

void main() => runApp(const BeautyHub());
const berry = Color(0xff762941);
const paper = Color(0xfffffbf9);
const ink = Color(0xff302125);
const blush = Color(0xfff9e8e7);

class BeautyHub extends StatelessWidget {
  const BeautyHub({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Beauty Hub', debugShowCheckedModeBanner: false,
    theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: berry, primary: berry, surface: paper),
      scaffoldBackgroundColor: paper, useMaterial3: true,
      inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
      textTheme: const TextTheme(bodyMedium: TextStyle(color: ink))),
    home: const LoginPage(),
  );
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}
class _LoginPageState extends State<LoginPage> with WidgetsBindingObserver {
  Timer? sessionTimer;
  @override void initState(){super.initState();WidgetsBinding.instance.addObserver(this);sessionTimer=Timer.periodic(const Duration(seconds:5),(_){if(user!=null){try{api?.checkSession();}catch(_){}}});}
  @override void didChangeAppLifecycleState(AppLifecycleState state){if(state==AppLifecycleState.resumed&&user!=null)validateSession();}
  Future<void> validateSession() async {final current=api;try{final result=await current?.request('/api/auth/me') as Map;if(mounted&&identical(current,api)&&result['role']!=user?['role'])expire();}catch(e){if(e is ApiException&&e.status==401&&identical(current,api))expire();}}
  void expire(){if(!mounted)return;api?.close();api=null;Navigator.of(context).popUntil((route)=>route.isFirst);setState((){user=null;guest=false;busy=false;password.clear();error='Session expired. Please sign in again.';});}
  final server = TextEditingController(text: const String.fromEnvironment('API_ORIGIN'));
  final identifier = TextEditingController();
  final password = TextEditingController();
  bool busy = false;
  bool guest = false;
  String? error;
  BeautyApi? api;
  Map<String, dynamic>? user;

  Future<void> checkConnection() async {
    setState((){busy=true;error=null;});
    BeautyApi? probe;
    try{probe=BeautyApi(Uri.parse(server.text.trim()));await probe.checkBackend();if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Backend and product catalog reachable')));}
    catch(e){if(mounted)setState(()=>error=e is ApiException?e.message:'Connection failed. Check HTTPS backend URL.');}
    finally{probe?.close();if(mounted)setState(()=>busy=false);}
  }
  Future<void> signIn() async {
    setState(() { busy = true; error = null; });
    try {
      api?.close();
      api = BeautyApi(Uri.parse(server.text.trim()));
      api!.onExpired=expire;
      final result = await api!.login(identifier.text.trim(), password.text);
      if (!mounted) return;
      if(!['customer','admin','delivery_executive'].contains(result['role'])){api?.close();throw const ApiException(403,'Unsupported account role');}
      if(result['role']=='customer') await GuestCart(api!).merge(result['id'].toString());
      if(!mounted)return;
      password.clear();
      setState(() {user = result;guest=false;});
    } catch (e) {
      api?.close();password.clear();
      if (mounted) setState(() => error = e is ApiException ? e.message : 'Unable to connect. Check the HTTPS server address.');
    } finally { if (mounted) setState(() => busy = false); }
  }
  Future<void> authForm(bool register) async {
    try {
      api?.close();
      api = BeautyApi(Uri.parse(server.text.trim()));
      if (!mounted) return;
      final values = await editFields(context, register ? 'Create account' : 'Reset password',
        register ? {'name':'','email':'','phone':'','password':'','customer_type':'retail','profile_avatar':''} : {'identifier':''});
      if(values == null || !mounted) return;
      await api!.request(register ? '/api/auth/register' : '/api/auth/password/request',method:'POST',body:values);
      if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(register?'Account created. Please log in.':'If eligible, a reset link will be sent.')));
    } catch(e) { if(mounted)setState(()=>error=e.toString()); }
  }
  Future<void> resetFromLink() async {
    try {
      final origin=Uri.parse(server.text.trim());
      final values=await editFields(context,'Reset using received link',{'reset_link':'','new_password':''});
      if(values==null||!mounted)return;
      final link=Uri.parse(values['reset_link'].toString());
      final token=link.queryParameters['token']??'';
      if(link.origin!=origin.origin||token.length!=64||!RegExp(r'^[a-fA-F0-9]+$').hasMatch(token))throw Exception('Invalid reset link for this server.');
      final resetApi=BeautyApi(origin);
      try{await resetApi.request('/api/auth/password/reset',method:'POST',body:{'token':token,'password':values['new_password']});}finally{resetApi.close();}
      if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Password reset. Log in again.')));
    }catch(e){if(mounted)setState(()=>error=e.toString());}
  }
  Future<void> signOut() async {
    setState(() => busy = true);
    try { await api?.logout(); } catch (_) {}
    api?.close();api=null;password.clear();
    if (mounted) setState(() { user = null; busy = false; });
  }
  @override
  void dispose() { sessionTimer?.cancel();WidgetsBinding.instance.removeObserver(this);server.dispose(); identifier.dispose(); password.dispose(); api?.close(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final role = user?['role']?.toString();
    if (guest && api != null) return Storefront(api:api!,guest:true,onAccount:()async{if(mounted)setState(()=>guest=false);});
    if (role == 'delivery_executive' && api != null) return DeliveryHome(api:api!,onLogout:signOut);
    if (role == 'admin' && api != null) return AdminHome(api:api!,onLogout:signOut);
    if (role == 'customer' && api != null) {
      return Storefront(api: api!, onAccount: signOut);
    }
    return Scaffold(appBar: AppBar(title: const Text('Beauty Hub'), backgroundColor: blush),
      body: SafeArea(child: Center(child: SingleChildScrollView(padding: const EdgeInsets.all(24),
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 460), child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (user == null) ...[
              const Text('Welcome to', textAlign: TextAlign.center),
              const Text('Beauty Hub', textAlign: TextAlign.center, style: TextStyle(fontSize: 38, color: berry, fontFamily: 'serif')),
              const SizedBox(height: 24),
              TextField(controller: server, enabled: !busy && const String.fromEnvironment('API_ORIGIN').isEmpty, keyboardType: TextInputType.url, decoration: const InputDecoration(labelText: 'HTTPS server address')),
              OutlinedButton(onPressed:busy?null:checkConnection,child:const Text('Test backend connection')),
              const SizedBox(height: 12),
              TextField(controller: identifier, enabled: !busy, decoration: const InputDecoration(labelText: 'Email, mobile number or staff username')),
              const SizedBox(height: 12),
              TextField(controller: password, enabled: !busy, obscureText: true, autocorrect:false, enableSuggestions:false, decoration: const InputDecoration(labelText: 'Password')),
              const SizedBox(height: 16),
              if (error != null) Text(error!, style: const TextStyle(color: berry)),
              FilledButton(onPressed: busy ? null : signIn, child: Text(busy ? 'Connecting…' : 'Log in')),
              TextButton(onPressed:busy?null:(){try{api?.close();api=BeautyApi(Uri.parse(server.text.trim()));setState(()=>guest=true);}catch(e){setState(()=>error=e.toString());}},child:const Text('Browse as guest')),
              TextButton(onPressed:busy?null:resetFromLink,child:const Text('Use received reset link')),
              TextButton(onPressed:busy?null:()=>authForm(true),child:const Text('Create an account')),
              TextButton(onPressed:busy?null:()=>authForm(false),child:const Text('Forgot password?')),
            ] else ...[
              Text('Welcome, ${user?['name'] ?? ''}', style: const TextStyle(fontSize: 26, color: berry)),
              Text(switch (role) {'admin' => 'Admin dashboard', 'delivery_executive' => 'Delivery executive dashboard', 'customer' => 'Customer dashboard', _ => 'Account'}),
              const Text('Module screens will be implemented in subsequent phases.'),
              OutlinedButton(onPressed: busy ? null : signOut, child: const Text('Log out')),
            ],
          ],
        )),
      ))),
    );
  }
}
