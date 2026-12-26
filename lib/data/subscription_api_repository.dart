import '../services/auth_http.dart';
import '../services/gemini_service.dart';

abstract interface class SubscriptionApiRepository {
  Future<({int statusCode, String body})> paymentStatus();
}

class BackendSubscriptionApiRepository implements SubscriptionApiRepository {
  const BackendSubscriptionApiRepository();

  @override
  Future<({int statusCode, String body})> paymentStatus() async {
    final response = await AuthHttp.get(
      Uri.parse('${GeminiService.serverUrl}/me/payment/status'),
    ).timeout(const Duration(seconds: 10));
    return (statusCode: response.statusCode, body: response.body);
  }
}
