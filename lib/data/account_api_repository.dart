import 'dart:convert';

import '../services/auth_http.dart';
import '../services/gemini_service.dart';

/// Account endpoints used by sign-in and account deletion.
abstract interface class AccountApiRepository {
  Future<void> register(String name);
  Future<({int status, String body})> deleteAccount();
}

/// Contains only the status code so logs cannot expose account data or tokens.
class AccountRegistrationException implements Exception {
  final int statusCode;
  const AccountRegistrationException(this.statusCode);

  @override
  String toString() => 'Account registration failed (HTTP $statusCode)';
}

class BackendAccountApiRepository implements AccountApiRepository {
  const BackendAccountApiRepository();

  @override
  Future<void> register(String name) async {
    final response = await AuthHttp.post(
      Uri.parse('${GeminiService.serverUrl}/register'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'name': name}),
    ).timeout(const Duration(seconds: 15));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw AccountRegistrationException(response.statusCode);
    }
  }

  @override
  Future<({int status, String body})> deleteAccount() async {
    final response = await AuthHttp.post(
      Uri.parse('${GeminiService.serverUrl}/account/delete'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(const <String, dynamic>{}),
    ).timeout(const Duration(seconds: 20));
    return (status: response.statusCode, body: utf8.decode(response.bodyBytes));
  }
}
