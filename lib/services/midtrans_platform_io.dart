import 'dart:convert';
import 'dart:io';

Future<Map<String, dynamic>> postJson(
  String url,
  Map<String, dynamic> body,
) async {
  final client = HttpClient();
  try {
    final uri = Uri.parse(url);
    final req = await client.postUrl(uri);
    req.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
    req.headers.set(HttpHeaders.acceptHeader, 'application/json');
    req.add(utf8.encode(jsonEncode(body)));
    final res = await req.close().timeout(const Duration(seconds: 15));
    final raw = await res.transform(utf8.decoder).join();
    final decoded = raw.isNotEmpty ? jsonDecode(raw) : <String, dynamic>{};
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw HttpException(
        'HTTP ${res.statusCode}: ${decoded['error'] ?? decoded['status_message'] ?? raw}',
        uri: uri,
      );
    }
    return Map<String, dynamic>.from(decoded as Map);
  } finally {
    client.close();
  }
}

Future<Map<String, dynamic>> getJson(String url) async {
  final client = HttpClient();
  try {
    final uri = Uri.parse(url);
    final req = await client.getUrl(uri);
    req.headers.set(HttpHeaders.acceptHeader, 'application/json');
    final res = await req.close().timeout(const Duration(seconds: 15));
    final raw = await res.transform(utf8.decoder).join();
    final decoded = raw.isNotEmpty ? jsonDecode(raw) : <String, dynamic>{};
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw HttpException(
        'HTTP ${res.statusCode}: ${decoded['error'] ?? decoded['status_message'] ?? raw}',
        uri: uri,
      );
    }
    return Map<String, dynamic>.from(decoded as Map);
  } finally {
    client.close();
  }
}

bool openExternalUrl(String url) => false;
