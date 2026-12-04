import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'package:http/http.dart' as http;

/// Free TURN relay (Metered Open Relay). Without it, calls between two
/// different networks (Wi-Fi <-> mobile data) usually cannot connect.
///
/// Sign up free at https://www.metered.ca/tools/openrelay/ , create an app,
/// then fill in the two values below (see the dashboard -> TURN Server).
///   kTurnApp  = your app name, e.g. "chatcall"  (chatcall.metered.live)
///   kTurnKey  = the API key of that app
const String kTurnApp = 'chatro';
const bool kForceRelay = false;
const String kTurnKey = '5b829006ccf3786183fea84e20533f7b9a57';

class IceServers {
  IceServers._();

  static const _stun = {
    'urls': ['stun:stun.l.google.com:19302', 'stun:stun1.l.google.com:19302'],
  };

  static List<dynamic>? _cache;
  static DateTime _cachedAt = DateTime.fromMillisecondsSinceEpoch(0);

  /// Fetch the TURN servers early so the first call does not wait for them.
  static Future<void> warmUp() async {
    await _turnServers();
  }

  /// The `createPeerConnection` configuration, with TURN when available.
  static Future<Map<String, dynamic>> config() async {
    final turn = await _turnServers();
    return {
      'iceServers': [_stun, ...turn],
      'sdpSemantics': 'unified-plan',
      // 'all' = try direct/STUN first and fall back to TURN. Forcing 'relay'
      // makes the call depend on BOTH phones getting TURN credentials in time;
      // if either side's fetch fails, the call hangs on "Connecting".
      // Set kForceRelay to true only to test TURN.
      if (kForceRelay && turn.isNotEmpty) 'iceTransportPolicy': 'relay',
    };
  }

  static Future<List<dynamic>> _turnServers() async {
    if (kTurnApp == 'YOUR-APP' || kTurnKey == 'YOUR-API-KEY') return const [];
    if (_cache != null &&
        DateTime.now().difference(_cachedAt) < const Duration(minutes: 30)) {
      return _cache!;
    }
    for (var attempt = 1; attempt <= 2; attempt++) {
      try {
        final r = await http
            .get(
              Uri.parse(
                'https://$kTurnApp.metered.live/api/v1/turn/credentials'
                '?apiKey=$kTurnKey',
              ),
            )
            .timeout(const Duration(seconds: 10));
        debugPrint('CC TURN fetch status: ${r.statusCode} (try $attempt)');
        if (r.statusCode == 200) {
          _cache = jsonDecode(r.body) as List<dynamic>;
          debugPrint('CC TURN servers received: ${_cache!.length}');
          _cachedAt = DateTime.now();
          return _cache!;
        }
      } catch (e) {
        debugPrint('CC TURN fetch error (try $attempt): $e');
      }
    }
    return _cache ?? const []; // never block a call because TURN failed
  }
}
