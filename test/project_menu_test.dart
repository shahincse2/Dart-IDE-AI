import 'package:dart_ide/widgets/project_menu.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<List<ProjectAction>> pumpMenu(WidgetTester tester) async {
    final chosen = <ProjectAction>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(child: ProjectMenu(onSelected: chosen.add)),
        ),
      ),
    );
    await tester.tap(find.byType(PopupMenuButton<ProjectAction>));
    await tester.pumpAndSettle();
    return chosen;
  }

  testWidgets('offers Rename, Export, Share and Delete', (tester) async {
    await pumpMenu(tester);

    expect(find.text('Rename'), findsOneWidget);
    expect(find.text('Export as ZIP'), findsOneWidget);
    expect(find.text('Share as ZIP'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);
  });

  testWidgets('Delete is the last item, apart from the others', (tester) async {
    await pumpMenu(tester);

    final deleteTop = tester.getTopLeft(find.text('Delete')).dy;
    for (final other in ['Rename', 'Export as ZIP', 'Share as ZIP']) {
      expect(tester.getTopLeft(find.text(other)).dy < deleteTop, isTrue, reason: other);
    }
  });

  for (final (title, action) in [
    ('Rename', ProjectAction.rename),
    ('Export as ZIP', ProjectAction.exportZip),
    ('Share as ZIP', ProjectAction.shareZip),
    ('Delete', ProjectAction.delete),
  ]) {
    testWidgets('choosing $title reports it', (tester) async {
      final chosen = await pumpMenu(tester);

      await tester.tap(find.text(title));
      await tester.pumpAndSettle();

      expect(chosen, [action]);
    });
  }
}
