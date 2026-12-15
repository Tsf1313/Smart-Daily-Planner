import 'dart:convert';
import 'dart:typed_data';

import 'package:smart_daily_planner/features/profile/data/profile_photo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_daily_planner/features/profile/presentation/pages/profile_page.dart';

void main() {
  testWidgets('preview, save and remove profile picture', (tester) async {
    final bytes = await tester.runAsync(
      () => squarePhoto(
        base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
        ),
      ),
    );
    expect(bytes, isNotNull);
    final writes = <Uint8List?>[];
    Future<void> edit(Uint8List? current, String action) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                child: const Text('Open'),
                onPressed: () => Navigator.push<bool>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => EditProfilePage(
                      key: UniqueKey(),
                      name: 'TSF',
                      email: 'student@example.org',
                      save: (_) async {},
                      initialPhoto: current,
                      pickPhoto: (_) async => bytes,
                      savePhoto: (b) async {
                        writes.add(b);
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Edit profile picture'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(action));
      await tester.pumpAndSettle();
      expect(writes.length, current == null ? 0 : 1);
      await tester.ensureVisible(find.text('Save Changes'));
      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();
    }

    await edit(null, 'Choose from gallery');
    expect(writes.single, bytes);
    await edit(bytes, 'Remove photo');
    expect(writes.last, isNull);
  });

  testWidgets('prevents blank names and saves a trimmed name', (tester) async {
    final saved = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.push<bool>(
                context,
                MaterialPageRoute(
                  builder: (_) => EditProfilePage(
                    name: 'TSF',
                    email: 'student@example.org',
                    save: (name) async {
                      saved.add(name);
                    },
                  ),
                ),
              ),
              child: const Text('Edit'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    expect(find.text('student@example.org'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '   ');
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a display name.'), findsOneWidget);
    expect(saved, isEmpty);
    await tester.enterText(find.byType(TextField), '  Swee Feng  ');
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();
    expect(saved, ['Swee Feng']);
    expect(find.text('Edit'), findsOneWidget);
  });
}
