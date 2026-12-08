import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/core/theme.dart';

/// Pins the bundled-font setup: the theme must resolve to the local families
/// `stitch_ui_refactoring_assistant` declares (no runtime fetch), and each
/// asset must be a valid TrueType font.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('theme uses Instrument Sans for body and Wix Madefor for display', () {
    for (final theme in [MacroSnapTheme.light, MacroSnapTheme.dark]) {
      expect(
        theme.textTheme.bodyMedium?.fontFamily,
        startsWith('InstrumentSans'),
      );
      expect(
        theme.textTheme.bodyLarge?.fontFamily,
        startsWith('InstrumentSans'),
      );
      expect(
        theme.textTheme.titleMedium?.fontFamily,
        startsWith('InstrumentSans'),
      );
      expect(
        theme.textTheme.displayLarge?.fontFamily,
        startsWith('WixMadeforDisplay'),
      );
      expect(
        theme.textTheme.headlineLarge?.fontFamily,
        startsWith('InstrumentSans'),
      );
    }
  });

  test('every bundled design font is a valid TrueType font', () async {
    const families = {
      'assets/fonts/InstrumentSans.ttf': 150000,
      'assets/fonts/WixMadeforDisplay.ttf': 120000,
      'assets/fonts/SplineSansMono.ttf': 90000,
    };
    for (final entry in families.entries) {
      final data = await rootBundle.load(entry.key);
      expect(
        data.lengthInBytes,
        greaterThan(entry.value),
        reason: '${entry.key} must not be a placeholder',
      );
      final bytes = data.buffer.asUint8List();
      // TrueType sfnt header: 0x00010000.
      expect(bytes.sublist(0, 4), [0x00, 0x01, 0x00, 0x00]);
    }
  });
}
