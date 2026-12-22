import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ritm/main.dart' show design;
import 'package:ritm/store.dart';
import 'package:ritm/today.dart';

import 'today_test.dart' show MemoryStore;

void main() {
  testWidgets('iOS, AMOLED and custom HEX', (t) async {
    t.view.physicalSize = const Size(320, 760);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    addTearDown(() => appearance.value = {});
    final saved = <String, String>{};
    await t.pumpWidget(
      ValueListenableBuilder<Map<String, String>>(
        valueListenable: appearance,
        builder: (_, p, child) => MaterialApp(
          theme: design(
            Brightness.dark,
            const Color(0xff007aff),
            p['amoled'] == '1',
          ),
          home: AppearancePage(save: (v) async => saved.addAll(v)),
        ),
      ),
    );
    expect(find.text('Стиль'), findsNothing);
    final standard = Theme.of(t.element(find.text('AMOLED')));
    await t.ensureVisible(find.text('AMOLED'));
    await t.pumpAndSettle();
    await t.tap(find.text('AMOLED'));
    await t.pumpAndSettle();
    expect(
      Theme.of(t.element(find.text('AMOLED'))).scaffoldBackgroundColor,
      Colors.black,
    );
    final black = Theme.of(t.element(find.text('AMOLED')));
    expect(black.cardTheme.color, isNot(standard.cardTheme.color));
    expect(
      black.colorScheme.secondaryContainer,
      isNot(standard.colorScheme.secondaryContainer),
    );
    expect(
      black.dialogTheme.backgroundColor,
      isNot(standard.dialogTheme.backgroundColor),
    );
    await t.ensureVisible(find.text('По умолчанию'));
    await t.pumpAndSettle();
    await t.tap(find.text('По умолчанию'));
    await t.pumpAndSettle();
    expect(
      Theme.of(t.element(find.text('AMOLED'))).scaffoldBackgroundColor,
      standard.scaffoldBackgroundColor,
    );
    await t.ensureVisible(find.text('Свой цвет'));
    await t.pumpAndSettle();
    await t.tap(find.text('Свой цвет'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), '#ab12cd');
    await t.pumpAndSettle();
    await t.tap(find.text('Применить').last);
    await t.pumpAndSettle();
    expect(saved, isEmpty);
    expect(appearance.value['accent'], 'AB12CD');
    await t.ensureVisible(find.byTooltip('#007AFF'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('#007AFF'));
    await t.pumpAndSettle();
    await t.tap(find.text('Применить'));
    await t.pumpAndSettle();
    expect(saved['accent'], '');
    expect(
      find.descendant(
        of: find.byTooltip('#007AFF'),
        matching: find.byIcon(Icons.check),
      ),
      findsOneWidget,
    );
    expect(t.takeException(), isNull);
  });

  for (final mode in Brightness.values) {
    testWidgets('iOS with a custom accent in $mode', (t) async {
      t.view.physicalSize = const Size(320, 720);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final style = design(mode, const Color(0xff6750a4));
      expect(style.platform, TargetPlatform.iOS);
      expect(
        style.colorScheme.primary,
        isNot(design(mode).colorScheme.primary),
      );
      final store = MemoryStore();
      store.habits.add(Habit(1, 'Чтение', 1, nowDay));
      await t.pumpWidget(MaterialApp(theme: style, home: Today(store)));
      await t.pumpAndSettle();
      expect(find.text('Чтение'), findsOneWidget);
      final matrix = t.widget<HomeMatrix>(find.byType(HomeMatrix));
      expect(matrix.days.length, 210);
      expect(find.byType(NavigationBar), findsNothing);
      expect(
        t.getSize(find.byKey(const ValueKey('iosDock'))).width,
        lessThan(320),
      );
      expect(matrix.square, isFalse);
      expect(t.takeException(), isNull);
    });
  }
}
