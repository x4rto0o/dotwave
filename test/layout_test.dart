import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ritm/store.dart';
import 'package:ritm/today.dart';
import 'package:sqflite/sqflite.dart';

import 'today_test.dart' show MemoryStore;

class _Prefs extends Fake implements Database {
  String compact = '1';
  @override
  dynamic noSuchMethod(Invocation i) {
    if (i.memberName == #query) {
      return Future.value(<RowData>[
        {'k': 'compact', 'v': compact},
      ]);
    }
    if (i.memberName == #insert) {
      compact = (i.positionalArguments[1] as RowData)['v'] as String;
      return Future.value(1);
    }
    return super.noSuchMethod(i);
  }
}

class _Store extends MemoryStore {
  @override
  final _Prefs db = _Prefs();
}

void main() {
  testWidgets(
    'Switch views, open calendar and start a note without a check-in',
    (t) async {
      t.view.physicalSize = const Size(320, 800);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final store = _Store();
      final h = Habit(1, 'Чтение', 1, nowDay - 50);
      store.habits.add(h);
      store.habits.addAll([
        Habit(2, 'Спорт', 1, nowDay),
        Habit(3, 'Вода', 1, nowDay),
      ]);
      await t.pumpWidget(MaterialApp(home: Today(store)));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Последние 5 дней'));
      await t.pumpAndSettle();
      expect(find.text('За 5 дней'), findsOneWidget);
      await t.tap(find.byTooltip('За месяц'));
      await t.pumpAndSettle();
      final cards = find.byType(Card);
      expect(cards, findsNWidgets(3));
      for (int i = 0; i < 3; i++) {
        final size = t.getSize(cards.at(i));
        expect(size.width, size.height);
        expect(
          find.descendant(of: cards.at(i), matching: find.byType(AspectRatio)),
          findsNWidgets(42),
        );
      }
      expect(t.getTopLeft(cards.first).dy, t.getTopLeft(cards.at(1)).dy);
      expect(t.getTopLeft(cards.first).dx, t.getTopLeft(cards.last).dx);
      expect(
        t.getTopLeft(cards.last).dy,
        greaterThan(t.getBottomLeft(cards.first).dy),
      );
      await t.tap(find.textContaining('Чтение'));
      await t.pumpAndSettle();
      final date = find.text('${dateOf(nowDay).day}').last;
      await t.scrollUntilVisible(
        date,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await t.ensureVisible(date);
      await t.pumpAndSettle();
      await t.longPress(date);
      await t.pumpAndSettle();
      expect(find.textContaining('Заметка ·'), findsOneWidget);
      await t.tap(find.text('Назад'));
      await t.pumpAndSettle();
      expect(h.history, isEmpty);
    },
  );

  testWidgets('Full wide grid opens a column and retains older weeks', (
    t,
  ) async {
    t.view.physicalSize = const Size(360, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final today = nowDay;
    final start = boundary(today, 1) - 209 * 7;
    final h = Habit(
      1,
      'Прогулка',
      1,
      start,
      schedule: [(from: start, period: 1, goal: 1)],
    );
    for (var d = start; d <= today; d += 7) {
      h.history[d] = 1;
    }
    final store = _Store();
    store.db.compact = '0';
    store.habits.add(h);
    await t.pumpWidget(MaterialApp(home: Today(store)));
    await t.pumpAndSettle();
    final size = t.getSize(
      find
          .descendant(
            of: find.byType(Card).first,
            matching: find.byType(Material),
          )
          .first,
    );
    expect(size.width / size.height, closeTo(3, .45));
    expect(find.byType(AspectRatio), findsNWidgets(210));
    expect(
      find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label?.endsWith('1 из 1') == true,
      ),
      findsNWidgets(203),
    );
    await t.tap(find.text('Прогулка'));
    await t.pumpAndSettle();
    expect(find.text('История прогресса'), findsOneWidget);
    expect(find.textContaining(full(start + 140 * 7)), findsOneWidget);
    for (var i = 0; i < 2; i++) {
      await t.tap(find.byTooltip('Предыдущие периоды'));
      await t.pumpAndSettle();
    }
    expect(find.textContaining(full(start)), findsOneWidget);
    expect(find.byIcon(Icons.check), findsNWidgets(70));
    await t.tap(find.byTooltip('Следующие периоды'));
    await t.pumpAndSettle();
    expect(find.byIcon(Icons.check), findsNWidgets(70));
    expect(h.history.length, 210);
  });

  testWidgets('70 cells for each cadence, aligned buttons and saved layout', (
    t,
  ) async {
    t.view.physicalSize = const Size(320, 1300);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final store = _Store();
    for (final p in [2, 0, 1]) {
      store.habits.add(
        Habit(
          p + 1,
          periods[p],
          1 + p,
          nowDay - 2500,
          schedule: [(from: nowDay - 2500, period: p, goal: 1 + p)],
        ),
      );
    }
    await t.pumpWidget(MaterialApp(home: Today(store)));
    await t.pumpAndSettle();
    for (final p in periods) {
      final card = find.ancestor(of: find.text(p), matching: find.byType(Card));
      expect(
        find.descendant(of: card, matching: find.byType(AspectRatio)),
        findsNWidgets(70),
      );
      expect(t.getSize(card), t.getSize(find.byType(Card).first));
    }
    expect(
      t.getCenter(find.text('Отметить')).dy,
      t.getCenter(find.textContaining('0 / 3')).dy,
    );
    await t.tap(find.byTooltip('Вид и порядок'));
    await t.pumpAndSettle();
    await t.tap(
      find.widgetWithText(CheckedPopupMenuItem<String>, '1 привычка в ряду'),
    );
    await t.pumpAndSettle();
    expect(store.db.compact, '0');
    expect(t.getSize(find.byType(Card).first).width, greaterThan(240));
    await t.tap(find.byTooltip('Настройки'));
    await t.pumpAndSettle();
    await t.tap(find.text('2'));
    await t.pumpAndSettle();
    expect(store.db.compact, '1');
  });
}
