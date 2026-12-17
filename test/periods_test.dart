import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ritm/store.dart';
import 'package:ritm/today.dart';

import 'today_test.dart' show MemoryStore;

void main() {
  test('Calendar week across New Year, multiple logs and missed week', () {
    final monday = dayOf(DateTime(2024, 12, 30));
    final h = Habit(
      1,
      'Зал',
      3,
      monday,
      schedule: [(from: monday, goal: 3, period: 1)],
    );
    h.history.addAll({monday: 2, monday + 6: 1, monday + 8: 3});
    expect(h.count(monday + 4), 3);
    expect(h.streak(monday + 14), 2);
    expect(h.streak(monday + 21), 0);
    expect(h.best, 2);
  });
  test('Leap month, partial first month and revised target', () {
    final start = dayOf(DateTime(2024, 2, 20)),
        march = dayOf(DateTime(2024, 3));
    final h = Habit(
      1,
      'Поездка',
      1,
      start,
      schedule: [
        (from: start, goal: 1, period: 2),
        (from: march, goal: 2, period: 2),
      ],
    );
    h.history.addAll({march - 1: 1, march: 1});
    expect(h.last(start), march - 1);
    expect(h.first(march - 1), start);
    expect(h.streak(march + 18), 1);
    h.history[march + 20] = 1;
    expect(h.streak(march + 22), 2);
  });
  test('Switch cadence starts independent streak', () {
    final h = Habit(
      1,
      'Test',
      1,
      1,
      schedule: [(from: 1, goal: 1, period: 0), (from: 3, goal: 1, period: 1)],
    );
    h.history.addAll({1: 1, 2: 1, 3: 1});
    expect(h.streak(3), 1);
    expect(h.streak(2), 2);
  });
  test('Reject unknown and malformed backups', () {
    expect(() => Snapshot.parse('{"ritm":2}'), throwsFormatException);
    expect(
      () => Snapshot.parse('{"ritm":1,"habits":[],"events":[{}]}'),
      throwsFormatException,
    );
  });
  testWidgets('Analytics, settings, journal and back', (t) async {
    t.view.physicalSize = const Size(360, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final s = MemoryStore();
    await s.add('Прогулка', 1);
    await t.pumpWidget(MaterialApp(home: Today(s)));
    await t.pumpAndSettle();
    for (final name in ['Аналитика', 'Настройки']) {
      await t.tap(find.byTooltip(name));
      await t.pumpAndSettle();
      await t.pageBack();
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    }
    await t.tap(find.text('Прогулка'));
    await t.pumpAndSettle();
    expect(find.text('Добавить выполнение'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.byTooltip('Аналитика'), findsOneWidget);
  });
}
