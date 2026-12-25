// FR-31-37: the sheet offered on opening the app.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab/features/news_support_updates/presentation/update_prompt_sheet.dart';

void main() {
  testWidgets('Update now is true, Later is false (FR-31-37)', (t) async {
    bool? answer;
    await t.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (c) => TextButton(
            onPressed: () async =>
                answer = await UpdatePromptSheet.show(c, '9.9.9'),
            child: const Text('go'),
          ),
        ),
      ),
    );
    for (final (key, want) in [
      ('update-prompt-now', true),
      ('update-prompt-later', false),
    ]) {
      await t.tap(find.text('go'));
      await t.pumpAndSettle();
      expect(find.text('Update 9.9.9 available'), findsOneWidget);
      await t.tap(find.byKey(Key(key)));
      await t.pumpAndSettle();
      expect(answer, want);
    }
  });
}
