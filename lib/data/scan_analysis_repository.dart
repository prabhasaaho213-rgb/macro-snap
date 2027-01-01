import 'package:flutter/foundation.dart';

import '../services/gemini_service.dart';
import '../services/scan_gate.dart';

/// Access and usage accounting for the shared photo, recheck and typed-estimate allowance.
abstract interface class ScanAllowance {
  ValueListenable<int?> get remaining;
  Future<bool> canScan();
  Future<bool> refreshFromServer({bool force = false});
  Future<int> getScansRemaining();
  Future<int> incrementScan();
  Future<void> recordServerCounts({
    required int used,
    int? limit,
    DateTime? resetAt,
  });
  Future<void> markLimitReached({int? used, DateTime? resetAt});
}

class LocalScanAllowance implements ScanAllowance {
  const LocalScanAllowance();
  @override
  ValueListenable<int?> get remaining => ScanGate.remaining;
  @override
  Future<bool> canScan() => ScanGate.canScan();
  @override
  Future<bool> refreshFromServer({bool force = false}) =>
      ScanGate.refreshFromServer(force: force);
  @override
  Future<int> getScansRemaining() => ScanGate.getScansRemaining();
  @override
  Future<int> incrementScan() => ScanGate.incrementScan();
  @override
  Future<void> recordServerCounts({
    required int used,
    int? limit,
    DateTime? resetAt,
  }) => ScanGate.recordServerCounts(used: used, limit: limit, resetAt: resetAt);
  @override
  Future<void> markLimitReached({int? used, DateTime? resetAt}) =>
      ScanGate.markLimitReached(used: used, resetAt: resetAt);
}

/// Scan analysis boundary. The server remains authoritative for scan limits.
abstract interface class ScanAnalysisRepository {
  bool get isAvailable;

  Future<NutritionResult> analyze(
    String imagePath, {
    Map<String, dynamic>? itemNameCorrection,
  });
}

class GeminiScanAnalysisRepository implements ScanAnalysisRepository {
  const GeminiScanAnalysisRepository();

  @override
  bool get isAvailable => GeminiService.hasServerUrl;

  @override
  Future<NutritionResult> analyze(
    String imagePath, {
    Map<String, dynamic>? itemNameCorrection,
  }) => GeminiService.analyzeFoodImage(
    imagePath,
    itemNameCorrection: itemNameCorrection,
  );
}
