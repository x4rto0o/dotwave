import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ritm/store.dart';
import 'package:ritm/today.dart';

import 'today_test.dart' show MemoryStore;

class FailedWrite extends MemoryStore {
  @override
  Future<void> set(Habit habit, int day, int value) async =>
      throw StateError('write failed');
}

void main() {
  final day = dayOf(DateTime.now());
  Future<void> show(WidgetTester t, MemoryStore s) async {
    t.view.physicalSize = const Size(360, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: Today(s)));
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.tap(f);
    await t.pumpAndSettle();
  }

  testWidgets('Select and change style without losing history', (t) async {
    final s = MemoryStore();
    await show(t, s);
    await tap(t, find.text('Создать привычку'));
    await t.enterText(find.byType(TextField).first, 'Вода');
    await t.pumpAndSettle();
    await tap(t, find.byTooltip('Синий'));
    await tap(t, find.text('💧'));
    await tap(t, find.text('Добавить'));
    expect(s.habits.single.icon, '💧');
    expect(s.habits.single.color, 0xff2856ad);
    await tap(t, find.byTooltip('Отметить'));
    await tap(t, find.byTooltip('Цвет и значок'));
    await tap(t, find.byTooltip('Красный'));
    await tap(t, find.text('🎯'));
    await tap(t, find.text('Сохранить'));
    expect(s.habits.single.icon, '🎯');
    expect(s.habits.single.color, 0xffb33530);
    expect(s.habits.single.count(day), 1);
  });
  testWidgets('Whitespace, length limit, cancellation', (t) async {
    final s = MemoryStore();
    await show(t, s);
    await tap(t, find.text('Создать привычку'));
    await t.enterText(find.byType(TextField).first, '   ');
    await t.pumpAndSettle();
    expect(
      t
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Добавить'))
          .onPressed,
      isNull,
    );
    await t.enterText(find.byType(TextField).first, 'я' * 40);
    await t.pumpAndSettle();
    expect(
      t
          .widget<EditableText>(find.byType(EditableText).first)
          .controller
          .text
          .length,
      35,
    );
    await tap(t, find.text('Назад'));
    expect(s.habits, isEmpty);
  });
  for (final goal in [4, 8]) {
    testWidgets('Counter 0 to $goal and back', (t) async {
      final s = MemoryStore();
      await show(t, s);
      await tap(t, find.text('Создать привычку'));
      await t.enterText(find.byType(TextField).first, ' Вода ');
      await t.pumpAndSettle();
      await tap(t, find.text(goal == 4 ? '4 раза' : '8 раз'));
      await tap(t, find.text('Добавить'));
      final h = s.habits.single;
      expect(h.name, 'Вода');
      expect(h.goal, goal);
      final minus = find.widgetWithIcon(IconButton, Icons.remove);
      expect(t.widget<IconButton>(minus).onPressed, isNull);
      for (int i = 0; i < goal; i++) {
        await tap(t, find.textContaining('$i / $goal'));
        expect(h.count(day), i + 1);
      }
      expect(find.text('1 из 1'), findsOneWidget);
      expect(
        t
            .widget<FilledButton>(
              find.ancestor(
                of: find.textContaining('$goal / $goal'),
                matching: find.byType(FilledButton),
              ),
            )
            .onPressed,
        isNull,
      );
      await tap(t, minus);
      expect(h.count(day), goal - 1);
      await tap(t, find.text('Отменить'));
      expect(h.count(day), goal);
    });
  }
  testWidgets('Only two active dates, correction and undo', (t) async {
    final s = MemoryStore();
    final h = Habit(1, 'Вода', 4, day - 1);
    s.habits.add(h);
    await show(t, s);
    final grid = find.byType(HomeMatrix);
    final days = t.widget<HomeMatrix>(grid).days;
    expect(days.where((d) => d >= h.start && d <= day).length, 2);
    final i = days.indexOf(day - 1);
    final pitch = t.getSize(grid).height / 7;
    await t.tapAt(
      t.getTopLeft(grid) + Offset((i ~/ 7 + .5) * pitch, (i % 7 + .5) * pitch),
    );
    await t.pumpAndSettle();
    expect(find.text(full(day - 1)), findsOneWidget);
    await tap(t, find.byIcon(Icons.edit_outlined));
    await tap(t, find.text('4 из 4'));
    expect(h.streak(day), 1);
    await tap(t, find.text('Отменить'));
    expect(h.streak(day), 0);
  });
  testWidgets('Failed write does not mark habit', (t) async {
    final s = FailedWrite();
    await s.add('Прогулка', 1);
    await show(t, s);
    await tap(t, find.byTooltip('Отметить'));
    expect(find.text('Ошибка базы данных'), findsOneWidget);
    expect(find.text('0 из 1'), findsOneWidget);
  });
}
