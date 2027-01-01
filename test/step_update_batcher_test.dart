import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/services/step_update_batcher.dart';

void main() {
  testWidgets('sensor bursts coalesce display and persistence updates', (
    tester,
  ) async {
    var displays = 0;
    var saves = 0;
    final batcher = StepUpdateBatcher(
      onDisplay: () => displays++,
      onPersist: () async {
        saves++;
      },
    );
    batcher.changed();
    expect(displays, 1);
    for (var i = 0; i < 20; i++) {
      batcher.changed();
    }
    expect(displays, 1);
    expect(saves, 0);
    await tester.pump(const Duration(seconds: 1));
    expect(displays, 2);
    batcher.changed();
    await batcher.flush();
    expect(displays, 3);
    expect(saves, 1);
    await tester.pump(const Duration(seconds: 10));
    expect(saves, 1);
    expect(displays, 3);
  });

  testWidgets('continuous walking persists periodically', (tester) async {
    var saves = 0;
    final batcher = StepUpdateBatcher(
      onDisplay: () {},
      onPersist: () async {
        saves++;
      },
    );
    batcher.changed();
    await tester.pump(const Duration(seconds: 5));
    expect(saves, 1);
    batcher.changed();
    await tester.pump(const Duration(seconds: 5));
    expect(saves, 2);
    await batcher.flush();
  });
}
