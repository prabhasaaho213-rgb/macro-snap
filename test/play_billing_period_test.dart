import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/services/play_billing_service.dart';

void main() {
  test('matches equivalent yearly periods without mixing plans', () {
    expect(matchesPlayBillingPeriod(PlayBillingService.monthlyId, 'P1M'), isTrue);
    expect(matchesPlayBillingPeriod(PlayBillingService.yearlyId, 'P1Y'), isTrue);
    expect(matchesPlayBillingPeriod(PlayBillingService.yearlyId, 'P12M'), isTrue);
    expect(matchesPlayBillingPeriod(PlayBillingService.monthlyId, 'P12M'), isFalse);
    expect(matchesPlayBillingPeriod(PlayBillingService.yearlyId, 'P1M'), isFalse);
    expect(matchesPlayBillingPeriod('unknown', 'P1M'), isFalse);
  });
}
