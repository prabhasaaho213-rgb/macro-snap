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
                const SizedBox(height: 12),
                _DailyRequestProgress(
                  requests: data.today['requests'] as num?,
                  target: data.json['dailyRequestTarget'] as num?,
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
                for (final entry
                    in (data.today['operationUsage'] as Map? ?? const {})
                        .entries)
                  if (entry.value is Map)
                    Text(
                      '${entry.key} · ${_cost(Map<String, dynamic>.from(entry.value as Map))}',
                      style: StitchTokens.labelSm,
                    ),
                for (final entry
                    in (data.today['localResults'] as Map? ?? const {}).entries)
                  Text(
                    'Local ${entry.key}: ${entry.value}',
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

/// Progress against the configured app alert target, not a Google quota.
class _DailyRequestProgress extends StatelessWidget {
  const _DailyRequestProgress({required this.requests, required this.target});
  final num? requests;
  final num? target;

  @override
  Widget build(BuildContext context) {
    final limit = target?.toDouble();
    final count = requests?.toDouble();
    if (limit == null ||
        !limit.isFinite ||
        limit <= 0 ||
        count == null ||
        !count.isFinite ||
        count < 0) {
      return Text(
        'Daily request target unavailable',
        style: StitchTokens.labelSm,
      );
    }
    final ratio = count / limit;
    final percent = ratio * 100;
    final percentage = percent > 0 && percent < 1
        ? '<1%'
        : '${percent.round()}%';
    final color = ratio >= 1
        ? StitchTokens.error
        : ratio >= 0.8
        ? StitchTokens.emberOrange
        : StitchTokens.secondary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Daily request target · ${requests!.toInt()} / ${target!.toInt()}',
                style: StitchTokens.labelSm,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              percentage,
              style: StitchTokens.bodyMd.copyWith(
                color: color,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(StitchTokens.radiusFull),
          child: LinearProgressIndicator(
            value: ratio.clamp(0.0, 1.0).toDouble(),
            minHeight: 8,
            color: color,
            backgroundColor: StitchTokens.surfaceContainerHighest,
            semanticsLabel: 'Daily request target usage, $percentage of target',
          ),
        ),
      ],
    );
  }
}
