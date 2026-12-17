import 'dart:convert';
import 'package:http/http.dart' as http;

class BeautyApi {
  BeautyApi(this.origin, {http.Client? client}) : _client = client ?? http.Client() {
    if (origin.scheme != 'https' || origin.host.isEmpty || origin.userInfo.isNotEmpty ||
        origin.path.isNotEmpty && origin.path != '/' || origin.hasQuery || origin.hasFragment) {
      throw ArgumentError('Use an HTTPS server origin');
    }
  }
  final Uri origin;
  final http.Client _client;
  String? _session;
  DateTime? idleUntil;
  void Function()? onExpired;
  bool _closed=false;
  void invalidate(){final hadSession=_session!=null;_session=null;idleUntil=null;if(hadSession)onExpired?.call();}
  void checkSession(){if(_closed)throw StateError('Client closed');if(idleUntil?.isBefore(DateTime.now())==true){invalidate();throw const ApiException(401,'Session expired');}}

  Future<dynamic> request(String path, {String method = 'GET', Map<String, dynamic>? body}) async {
    checkSession();
    if (!path.startsWith('/api/') || path.startsWith('//')) {
      throw ArgumentError('Invalid API path');
    }
    final uri = origin.resolve(path);
    if (uri.origin != origin.origin || !uri.path.startsWith('/api/') || uri.hasFragment) throw ArgumentError('Invalid API origin');
    final req = http.Request(method, uri)..followRedirects = false;
    req.headers['Accept'] = 'application/json';
    req.headers['Origin'] = origin.origin;
    if (_session != null) req.headers['Cookie'] = 'session=$_session';
    if (body != null) {
      req.headers['Content-Type'] = 'application/json';
      req.body = jsonEncode(body);
    }
    final response = await http.Response.fromStream(await _client.send(req).timeout(const Duration(seconds: 20))).timeout(const Duration(seconds: 20));
    if(_closed)throw StateError('Client closed');
    final cookie = response.headers['set-cookie'];
    if (cookie != null) {
      final match = RegExp(r'(?:^|,\s*)session=([^;]*)').firstMatch(cookie);
      if (match != null) _session = match.group(1)!.isEmpty ? null : match.group(1);
    }
    final deadline = int.tryParse(response.headers['x-session-idle-until'] ?? '');
    if (deadline != null) idleUntil = DateTime.fromMillisecondsSinceEpoch(deadline);
    if (response.statusCode == 401) invalidate();
    dynamic data;
    if (response.body.isNotEmpty) {
      try { data = jsonDecode(utf8.decode(response.bodyBytes)); } on FormatException { data = null; }
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(response.statusCode, data is Map ? (data['error'] ?? 'Request failed').toString() : 'Request failed');
    }
    return data;
  }

  Future<List<int>> adminCsv(String report,{int days=30}) async {
    checkSession();
    if(!['sales','orders'].contains(report))throw ArgumentError('Invalid report');
    final uri=origin.resolve('/api/admin/reports/$report.csv').replace(queryParameters:report=='sales'?{'days':'$days'}:null);
    final req=http.Request('GET',uri)..followRedirects=false;
    req.headers.addAll({'Accept':'text/csv','Origin':origin.origin,if(_session!=null)'Cookie':'session=$_session'});
    final response=await http.Response.fromStream(await _client.send(req).timeout(const Duration(seconds:20))).timeout(const Duration(seconds:20));
    if(response.statusCode==401)invalidate();
    if(response.statusCode!=200||!(response.headers['content-type']??'').startsWith('text/csv'))throw const ApiException(400,'CSV export unavailable');
    return response.bodyBytes;
  }
  Future<List<int>> invoicePdf(int id) async {
    checkSession();
    final req = http.Request('GET',origin.resolve('/api/orders/$id/invoice'))..followRedirects=false;
    req.headers.addAll({
      'Accept':'application/pdf', 'Origin':origin.origin,
      if(_session!=null)'Cookie':'session=$_session',
    });
    final response=await http.Response.fromStream(await _client.send(req).timeout(const Duration(seconds:20))).timeout(const Duration(seconds:20));
    if(response.statusCode==401)invalidate();
    if(response.statusCode!=200 || !(response.headers['content-type']??'').startsWith('application/pdf')) {
      throw const ApiException(400,'Invoice PDF unavailable');
    }
    return response.bodyBytes;
  }
  Future<void> checkBackend() async {
    checkSession();
    final req=http.Request('GET',origin.resolve('/health'))..followRedirects=false;
    final response=await http.Response.fromStream(await _client.send(req).timeout(const Duration(seconds:15))).timeout(const Duration(seconds:15));
    if(response.statusCode!=200)throw ApiException(response.statusCode,'Backend health check failed');
    final catalog=await request('/api/products?page=1&page_size=1');
    if(catalog is! Map||catalog['items'] is! List)throw const ApiException(502,'Unexpected catalog response');
  }
  Future<Map<String, dynamic>> login(String identifier, String password) async {
    await request('/api/auth/login', method: 'POST', body: {'email': identifier, 'password': password});
    return Map<String, dynamic>.from(await request('/api/auth/me') as Map);
  }
  Future<void> logout() async {
    try { await request('/api/auth/logout', method: 'POST'); }
    finally { _session = null; idleUntil = null; }
  }
  void close() { _closed=true;onExpired=null;_session=null;idleUntil=null;_client.close(); }
}
class ApiException implements Exception {
  const ApiException(this.status, this.message);
  final int status;
  final String message;
  @override
  String toString() => message;
}
