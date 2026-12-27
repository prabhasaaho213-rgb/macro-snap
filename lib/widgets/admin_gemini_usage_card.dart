import 'dart:convert';

import 'package:flutter/material.dart';

import '../services/auth_http.dart';
import '../services/gemini_service.dart';
import '../ui/stitch/stitch_tokens.dart';
import '../ui/stitch/stitch_widgets.dart';

class AdminGeminiUsage {
  const AdminGeminiUsage(this.json);
  final Map<String, dynamic> json;

  Map<String, dynamic> get today =>
      json['current'] as Map<String, dynamic>? ?? const {};
  Map<String, dynamic> get week =>
      json['week'] as Map<String, dynamic>? ?? const {};

  static Future<AdminGeminiUsage> fetch() async {
    final response = await AuthHttp.get(
      Uri.parse('${GeminiService.serverUrl}/admin/gemini-usage'),
    ).timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw StateError('Gemini usage unavailable');
    }
    return AdminGeminiUsage(jsonDecode(response.body) as Map<String, dynamic>);
  }
}

class AdminGeminiUsageCard extends StatefulWidget {
  const AdminGeminiUsageCard({super.key, required this.revision});
  final int revision;

  @override
  State<AdminGeminiUsageCard> createState() => _AdminGeminiUsageCardState();
}

class _AdminGeminiUsageCardState extends State<AdminGeminiUsageCard> {
  late Future<AdminGeminiUsage> _usage = AdminGeminiUsage.fetch();

  @override
  void didUpdateWidget(covariant AdminGeminiUsageCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.revision != widget.revision) {
      _usage = AdminGeminiUsage.fetch();
    }
  }

  String _cost(Map<String, dynamic> counts) {
    final unpriced = (counts['unpricedRequests'] as num?)?.toInt() ?? 0;
    final requests = (counts['requests'] as num?)?.toInt() ?? 0;
    final cost = (counts['estimatedUsd'] as num?)?.toDouble() ?? 0;
    if (requests > 0 && unpriced >= requests) return 'Cost unavailable';
    return '\$${cost.toStringAsFixed(4)}${unpriced > 0 ? ' + unpriced calls' : ''}';
  }

  @override
  Widget build(BuildContext context) {
    return StitchSurface.hero(
      child: FutureBuilder<AdminGeminiUsage>(
        future: _usage,
        builder: (context, snapshot) {
          final data = snapshot.data;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Gemini usage', style: StitchTokens.titleLg),
              const SizedBox(height: 8),
              if (snapshot.hasError)
                Text(
                  'Usage unavailable. Refresh the dashboard to retry.',
                  style: StitchTokens.bodyMd,
                )
              else if (data == null)
                const LinearProgressIndicator()
              else ...[
                Text(
                  'Model · ${data.json['model']}',
                  style: StitchTokens.bodyMd,
                ),
                if ((data.json['models'] as List? ?? const []).length > 1)
                  Text(
                    'Totals include: ${(data.json['models'] as List).join(', ')}',
                    style: StitchTokens.labelSm,
                  ),
                Text(
                  'Today (UTC) · ${data.json['today']}',
                  style: StitchTokens.labelSm,
                ),
                const SizedBox(height: 8),
                Text(
                  '${data.today['requests']} requests · ${_cost(data.today)}',
                  style: StitchTokens.titleLg,
                ),
                Text(
                  '${data.today['inputTokens']} input / ${data.today['outputTokens']} output tokens',
                  style: StitchTokens.bodyMd,
                ),
                Text(
                  '${data.today['failures']} failed · ${data.today['rateLimited']} rate limited',
                  style: StitchTokens.bodyMd,
                ),
                if (data.json['dailyRequestTarget'] != null)
                  Text(
                    'Daily request alert target: ${data.json['dailyRequestTarget']}',
                    style: StitchTokens.bodyMd,
                  ),
                if (data.json['dailyUsdTarget'] != null)
                  Text(
                    'Daily cost alert target: \$${data.json['dailyUsdTarget']}',
                    style: StitchTokens.bodyMd,
                  ),
                for (final alert in (data.json['alerts'] as List? ?? const []))
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      '⚠ ${_alertLabel(alert as Map<String, dynamic>)}',
                      style: StitchTokens.bodyMd.copyWith(
                        color: StitchTokens.emberOrange,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                Text(
                  'Last 7 UTC days · ${data.week['requests']} requests · ${_cost(data.week)}',
                  style: StitchTokens.bodyMd,
                ),
                for (final entry
                    in (data.today['operations'] as Map? ?? const {}).entries)
                  Text(
                    '${entry.key}: ${entry.value}',
                    style: StitchTokens.labelSm,
                  ),
                const SizedBox(height: 8),
                Text(
                  'Estimated from recorded calls since monitoring was enabled. '
                  'Targets are app alerts, not Google quotas.',
                  style: StitchTokens.labelSm,
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  String _alertLabel(Map<String, dynamic> alert) {
    final level = alert['level'] == 'critical' ? 'Target reached' : 'Warning';
    switch (alert['kind']) {
      case 'requests':
        return '$level · Daily request usage ${alert['value']} / ${alert['target']}';
      case 'cost':
        return '$level · Estimated daily cost is near or above target';
      case 'rate_limited':
        return 'Google returned ${alert['value']} rate-limit responses today';
      case 'unpriced':
        return '${alert['value']} calls lack a complete cost estimate';
      default:
        return level;
    }
  }
}
