import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

/// Address of your Cloudflare Worker (only needed for the online sender).
/// Leave as is if you are still using worker.py on your computer.
const String kPushUrl = 'https://chatcall-push.YOUR-NAME.workers.dev';

/// Asks the free online sender to ring / stop ringing the other phones.
/// Never throws: a failed push must not break the call itself.
class CallPushApi {
  CallPushApi._();

  static Future<void> notifyCall(String callId, {List<String>? only}) =>
      _post('/call', {'callId': callId, if (only != null) 'only': only});

  static Future<void> notifyCancel(String callId) =>
      _post('/cancel', {'callId': callId});

  static Future<void> _post(String path, Map<String, dynamic> body) async {
    if (kPushUrl.contains('YOUR-NAME')) return; // not configured yet
    try {
      final idToken = await FirebaseAuth.instance.currentUser?.getIdToken();
      if (idToken == null) return;
      await http
          .post(
            Uri.parse('$kPushUrl$path'),
            headers: {
              'Authorization': 'Bearer $idToken',
              'Content-Type': 'application/json',
            },
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 8));
    } catch (_) {}
  }
}
