// ignore: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;
import 'dart:convert';

Future<Map<String, dynamic>> postJson(
  String url,
  Map<String, dynamic> body,
) async {
  final req = await html.HttpRequest.request(
    url,
    method: 'POST',
    sendData: jsonEncode(body),
    requestHeaders: const {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    },
  ).timeout(const Duration(seconds: 15));

  final raw = req.responseText ?? '';
  final decoded = raw.isNotEmpty ? jsonDecode(raw) : <String, dynamic>{};
  final status = req.status ?? 500;
  if (status < 200 || status >= 300) {
    throw Exception(
      'HTTP $status: ${decoded['error'] ?? decoded['status_message'] ?? raw}',
    );
  }
  return Map<String, dynamic>.from(decoded as Map);
}

Future<Map<String, dynamic>> getJson(String url) async {
  final req = await html.HttpRequest.request(
    url,
    method: 'GET',
    requestHeaders: const {'Accept': 'application/json'},
  ).timeout(const Duration(seconds: 15));

  final raw = req.responseText ?? '';
  final decoded = raw.isNotEmpty ? jsonDecode(raw) : <String, dynamic>{};
  final status = req.status ?? 500;
  if (status < 200 || status >= 300) {
    throw Exception(
      'HTTP $status: ${decoded['error'] ?? decoded['status_message'] ?? raw}',
    );
  }
  return Map<String, dynamic>.from(decoded as Map);
}

bool openExternalUrl(String url) {
  html.window.open(url, '_blank');
  return true;
}
