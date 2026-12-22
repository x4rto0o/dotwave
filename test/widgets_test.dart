import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ritm/store.dart';
import 'package:ritm/today.dart';

import 'today_test.dart' show MemoryStore;

void main() {
  testWidgets('Widget manager configures the selected instance', (t) async {
    final messenger = t.binding.defaultBinaryMessenger;
    int? configured;
    final sizes = <int>[];
    messenger.setMockMethodCallHandler(widgets, (call) async {
      if (call.method == 'pin') {
        sizes.add(call.arguments as int);
        return true;
      }
      if (call.method == 'widgetIds') {
        return {
          '23': {
            'limit': 1,
            'ids': [1],
          },
          '49': {
            'limit': 3,
            'ids': [1, 2, 3],
          },
        };
      }
      if (call.method == 'configureWidget') configured = call.arguments as int;
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(widgets, null));
    final store = MemoryStore();
    store.habits.add(Habit(1, 'Прогулка', 1, nowDay));
    store.habits.addAll([
      Habit(2, 'Чтение', 1, nowDay),
      Habit(3, 'Вода', 1, nowDay),
    ]);
    await t.pumpWidget(MaterialApp(home: Today(store)));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Настройки'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Виджеты'));
    await t.tap(find.text('Виджеты'));
    await t.pumpAndSettle();
    expect(find.text('Прогулка'), findsWidgets);
    expect(find.text('Прогулка · Чтение · Вода'), findsOneWidget);
    expect(find.text('Виджет №2 · 4×1'), findsOneWidget);
    await t.tap(find.text('Виджет №2 · 4×1'));
    await t.pumpAndSettle();
    expect(configured, 49);
    for (final n in [2, 4]) {
      await t.tap(find.text('Виджеты'));
      await t.pumpAndSettle();
      await t.ensureVisible(find.text(n == 2 ? "2×2" : "4×1"));
      await t.tap(find.text(n == 2 ? "2×2" : "4×1"));
      await t.pumpAndSettle();
    }
    expect(sizes, [2, 4]);
  });
  testWidgets('Independent instance draft preserves hidden pins', (t) async {
    final bridge = t.binding.defaultBinaryMessenger;
    Map? saved;
    bridge.setMockMethodCallHandler(widgets, (call) async {
      if (call.method == 'widgetIds') {
        return {
          for (final i in [3, 4])
            '$i': {
              'limit': 3,
              'ids': [i],
              'selected': [i, i == 3 ? 4 : 3],
              'profile': 'sample',
              'style': {
                'auto': true,
                'opacity': 100,
                'accent': false,
                'theme': i == 3 ? 'light' : 'dark',
                'background': 'plain',
                'history': true,
                'streak': false,
              },
            },
        };
      }
      if (call.method == 'saveWidget') {
        saved = call.arguments;
        return true;
      }
      return null;
    });
    addTearDown(() => bridge.setMockMethodCallHandler(widgets, null));
    final store = MemoryStore()
      ..habits.addAll([
        Habit(3, 'Чтение', 1, nowDay),
        Habit(4, 'Вода', 1, nowDay),
      ]);
    await t.pumpWidget(MaterialApp(home: Today(store)));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Настройки'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Виджеты'));
    await t.pumpAndSettle();
    await t.tap(find.text('Виджеты'));
    await t.pumpAndSettle();
    await t.tap(find.text('Виджет №2 · 4×1'));
    await t.pumpAndSettle();
    expect(find.text('Тёмная'), findsOneWidget);
    await t.tap(find.text('Применить'));
    await t.pumpAndSettle();
    expect(saved?['id'], 4);
    expect(saved?['selected'], [4, 3]);
    expect(saved?['style']['theme'], 'dark');
  });
}
