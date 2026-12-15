import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/ui/stitch/stitch_tokens.dart';
import 'package:macro_snap/ui/stitch/stitch_widgets.dart';

void main() {
  test('card decoration defaults to the shared visible outline', () {
    final decoration = StitchTokens.cardDecoration();
    expect(decoration.color, StitchTokens.cardSurface);
    expect(decoration.border, Border.all(color: StitchTokens.outlineVariant));
    expect(decoration.gradient, isNotNull);
  });

  testWidgets('surface and material cards retain their outlines', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              StitchSurface(child: Text('Surface')),
              StitchSurface.hero(child: Text('Hero')),
              StitchSurface.interactive(child: Text('Interactive')),
              StitchCardMaterial(child: Text('Material')),
            ],
          ),
        ),
      ),
    );
    for (final label in ['Surface', 'Hero', 'Interactive']) {
      final container = tester.widget<Container>(
        find
            .ancestor(of: find.text(label), matching: find.byType(Container))
            .first,
      );
      final decoration = container.decoration! as BoxDecoration;
      expect(decoration.border, Border.all(color: StitchTokens.outlineVariant));
    }
    final ink = tester.widget<Ink>(
      find.descendant(
        of: find.byType(StitchCardMaterial),
        matching: find.byType(Ink),
      ),
    );
    expect(
      (ink.decoration! as BoxDecoration).border,
      Border.all(color: StitchTokens.outlineVariant),
    );
  });
}
