
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'auth_service.dart';

class ApiService {
  static const String baseUrl = 'http://localhost:3000';

  final AuthService _authService = AuthService();

  Future<List<dynamic>> getMessages() async {
    final token = await _authService.getToken();

    if (token == null || token.isEmpty) {
      throw Exception('Session expirée. Veuillez vous reconnecter.');
    }

    final response = await http.get(
      Uri.parse('$baseUrl/api/messages'),
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);

      if (data is List) {
        return data;
      }

      throw Exception('Format de messages invalide.');
    }

    if (response.statusCode == 401 || response.statusCode == 403) {
      throw Exception('Accès refusé. Veuillez vous reconnecter.');
    }

    throw Exception(
      'Impossible de récupérer les messages (HTTP ${response.statusCode}).',
    );
  }
}
