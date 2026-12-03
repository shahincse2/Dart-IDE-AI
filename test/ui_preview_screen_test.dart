import 'package:dart_ide/screens/ui_preview_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Lets the screen draw "Preparing", then build.
Future<void> afterPreparing(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump();
}

Widget screen(PreviewBuilder build, {String source = 'script'}) => MaterialApp(
      home: UiPreviewScreen(source: source, buildPreview: build),
    );

void main() {
  group('UiPreviewScreen', () {
    testWidgets('says Preparing first, then shows the built widget', (tester) async {
      await tester.pumpWidget(screen((source, context) => Text('built from $source')));

      expect(find.text('Preparing preview…'), findsOneWidget);
      expect(find.text('built from script'), findsNothing);

      await afterPreparing(tester);

      expect(find.text('Preparing preview…'), findsNothing);
      expect(find.text('built from script'), findsOneWidget);
    });

    testWidgets('shows the error when the script cannot be built', (tester) async {
      await tester.pumpWidget(
        screen((source, context) => throw StateError('something broke')),
      );

      await afterPreparing(tester);

      expect(find.text("Couldn't render this as a UI script"), findsOneWidget);
      expect(find.textContaining('something broke'), findsOneWidget);
      expect(find.textContaining("import 'package:flutter/material.dart'"), findsNothing);
    });

    testWidgets("a \"not found\" error hints at the missing import", (tester) async {
      await tester.pumpWidget(
        screen((source, context) => throw StateError("Type 'Widget' not found")),
      );

      await afterPreparing(tester);

      expect(find.textContaining("import 'package:flutter/material.dart'"), findsOneWidget);
    });

    testWidgets('Reload prepares and builds again', (tester) async {
      var builds = 0;
      await tester.pumpWidget(screen((source, context) => Text('build ${++builds}')));
      await afterPreparing(tester);
      expect(find.text('build 1'), findsOneWidget);

      await tester.tap(find.byTooltip('Reload'));
      await tester.pump();
      expect(find.text('Preparing preview…'), findsOneWidget);

      await afterPreparing(tester);

      expect(find.text('build 2'), findsOneWidget);
      expect(builds, 2);
    });

    testWidgets('Reload cannot be tapped while preparing', (tester) async {
      await tester.pumpWidget(screen((source, context) => const Text('x')));

      final button = tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.refresh_rounded));

      expect(button.onPressed, isNull);
      await afterPreparing(tester);
    });

    testWidgets('Close leaves the preview', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => UiPreviewScreen(
                    source: 's',
                    buildPreview: (source, context) => const Text('preview'),
                  ),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle(const Duration(milliseconds: 200));

      await tester.tap(find.byTooltip('Close preview'));
      await tester.pumpAndSettle();

      expect(find.text('preview'), findsNothing);
      expect(find.text('open'), findsOneWidget);
    });
  });
}
