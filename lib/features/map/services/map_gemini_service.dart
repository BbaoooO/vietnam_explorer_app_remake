import 'dart:convert';
import 'package:http/http.dart' as http;

import 'map_exception.dart';

class MapGeminiAction {
  const MapGeminiAction({
    required this.action,
    required this.query,
    required this.mode,
    required this.reply,
  });

  final String action;
  final String query;
  final String mode;
  final String reply;

  factory MapGeminiAction.fromJson(Map<String, dynamic> json) {
    return MapGeminiAction(
      action: json['action']?.toString() ?? 'chat',
      query: json['query']?.toString() ?? '',
      mode: json['mode']?.toString() ?? 'driving',
      reply: json['reply']?.toString() ?? '',
    );
  }
}

class MapGeminiService {
  static const _endpoint = String.fromEnvironment('GEMINI_PROXY_URL');

  static bool get isConfigured => _endpoint.isNotEmpty;

  static Future<MapGeminiAction> ask(String prompt) async {
    if (!isConfigured) {
      throw const MapRoutesException('Gemini server is not configured.');
    }

    final response = await http
        .post(
          Uri.parse(_endpoint),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'prompt': prompt}),
        )
        .timeout(const Duration(seconds: 30));

    if (response.statusCode != 200) {
      throw const MapRoutesException('Gemini is temporarily unavailable.');
    }

    final data = jsonDecode(utf8.decode(response.bodyBytes));

    return MapGeminiAction.fromJson(Map<String, dynamic>.from(data));
  }
}
