import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ritm/today.dart';

void main() {
  testWidgets('Search, switch and select vector and emoji', (t) async {
    expect(iconGroups.values.expand((e) => e).length, 192);
    expect(vectorIcons.length, greaterThan(180));
    String result = '🌱';
    await t.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                result =
                    await Navigator.push<String>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => IconLibrary(result, Colors.blue),
                      ),
                    ) ??
                    result;
              },
              child: const Text('Выбор'),
            ),
          ),
        ),
      ),
    );
    for (final mode in ['Векторные', 'Эмодзи']) {
      await t.tap(find.text('Выбор'));
      await t.pumpAndSettle();
      await t.tap(find.text(mode));
      await t.enterText(find.byType(TextField), 'бЕг');
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Бег'));
      await t.pumpAndSettle();
      expect(
        result,
        mode == 'Эмодзи' ? '🏃' : vectorKey(Icons.directions_run_outlined),
      );
    }
  });
}
