import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoScrollBehavior;
import 'package:ritm/main.dart' show design;
import 'package:ritm/store.dart';
import 'package:ritm/today.dart';

import 'today_test.dart' show MemoryStore;

void main() {
  Future<MemoryStore> show(WidgetTester t, {bool reduced = false}) async {
    t.view.physicalSize = const Size(360, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final s = MemoryStore();
    await s.add('Чтение', 1);
    await t.pumpWidget(
      MaterialApp(
        theme: design(Brightness.dark),
        scrollBehavior: const CupertinoScrollBehavior(),
        home: MediaQuery(
          data: MediaQueryData.fromView(t.view)
              .copyWith(disableAnimations: reduced),
          child: Today(s),
        ),
      ),
    );
    await t.pumpAndSettle();
    return s;
  }

  testWidgets('Pill moves continuously and handles a quick direction change', (
    t,
  ) async {
    await show(t);
    final pill = find.byKey(const ValueKey('activeView'));
    final x = t.getCenter(pill).dx;
    await t.tap(find.byTooltip('За месяц'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 75));
    expect(t.getCenter(pill).dx, inExclusiveRange(x, x + 320 / 3 * 2));
    final current = t.getCenter(pill).dx;
    await t.tap(find.byTooltip('Последние 5 дней'));
    await t.pump();
    expect(t.getCenter(pill).dx, closeTo(current, .1));
    await t.pumpAndSettle();
    expect(t.getCenter(pill).dx, closeTo(x + 320 / 3, .1));
    expect(find.text('За 5 дней'), findsOneWidget);
  });
  testWidgets('Journal supports interactive edge pop and Android back', (
    t,
  ) async {
    await show(t);
    await t.tap(find.text('Чтение'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 95));
    expect(t.getTopLeft(find.text('История прогресса')).dx, greaterThan(30));
    await t.pumpAndSettle();
    final drag = await t.startGesture(const Offset(3, 360));
    await drag.moveBy(const Offset(30, 0));
    await t.pump();
    await drag.moveBy(const Offset(220, 0));
    await t.pump();
    expect(t.getTopLeft(find.text('История прогресса')).dx, greaterThan(190));
    await drag.up();
    await t.pumpAndSettle();
    expect(find.text('История прогресса'), findsNothing);
    await t.tap(find.byTooltip('Настройки'));
    await t.pumpAndSettle();
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.byTooltip('Новая привычка'), findsOneWidget);
  });
  testWidgets('Closing the sheet by drag does not save a draft', (t) async {
    final store = await show(t);
    await t.tap(find.byTooltip('Новая привычка'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).first, 'Черновик');
    await t.flingFrom(const Offset(181, 83), const Offset(0, 600), 1500);
    await t.pumpAndSettle();
    expect(find.byType(NewHabit), findsNothing);
    expect(store.habits.length, 1);
  });
  testWidgets('Progress animates without extra writes', (t) async {
    final s = await show(t);
    await t.tap(find.byTooltip('Отметить'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 125));
    expect(
      t
          .widget<CircularProgressIndicator>(
            find.byType(CircularProgressIndicator),
          )
          .value,
      inExclusiveRange(0, 1),
    );
    await t.pumpAndSettle();
    expect(s.habits.single.count(nowDay), 1);
    await t.tap(find.text('Отменить'));
    await t.pumpAndSettle();
    expect(s.habits.single.count(nowDay), 0);
  });
  testWidgets('Reduced motion switches instantly and preserves navigation', (
    t,
  ) async {
    await show(t, reduced: true);
    final pill = find.byKey(const ValueKey('activeView'));
    final x = t.getCenter(pill).dx;
    await t.tap(find.byTooltip('За месяц'));
    await t.pump();
    await t.pump();
    expect(t.getCenter(pill).dx, closeTo(x + 320 / 3 * 2, .1));
    await t.tap(find.byTooltip('Настройки'));
    await t.pumpAndSettle();
    expect(find.text('Оформление'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.byTooltip('Карточки'), findsOneWidget);
  });
  testWidgets('Cancelled press and scroll release the card without writing', (
    t,
  ) async {
    final s = await show(t);
    final button = find.byTooltip('Отметить');
    final g = await t.startGesture(t.getCenter(button));
    await t.pump();
    await t.pump(const Duration(milliseconds: 80));
    final transforms = find.ancestor(
      of: button,
      matching: find.byType(Transform),
    );
    expect(
      t
          .widgetList<Transform>(transforms)
          .any((x) => x.transform.entry(0, 0) < .97),
      true,
    );
    await g.cancel();
    await t.pumpAndSettle();
    await t.drag(button, const Offset(0, -90));
    await t.pumpAndSettle();
    expect(s.habits.single.count(nowDay), 0);
    await t.pumpWidget(const SizedBox());
    await t.pumpAndSettle();
    expect(t.binding.transientCallbackCount, 0);
  });
  testWidgets('Motion preference interrupts a live spring', (t) async {
    final s = MemoryStore();
    await s.add('Шаги', 1);
    Future<void> put(bool reduced) => t.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: MediaQueryData.fromView(t.view)
              .copyWith(disableAnimations: reduced),
          child: Today(s),
        ),
      ),
    );
    await put(false);
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('За месяц'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 45));
    await put(true);
    await t.pump();
    final pos = t.getCenter(find.byKey(const ValueKey('activeView')));
    await t.pumpAndSettle();
    expect(t.getCenter(find.byKey(const ValueKey('activeView'))), pos);
    expect(pos.dx, greaterThan(450));
  });

  testWidgets(
    'A cancelled back gesture retains the journal and disposes tickers on close',
    (t) async {
      await show(t);
      await t.tap(find.text('Чтение'));
      await t.pumpAndSettle();
      final drag = await t.startGesture(const Offset(2, 340));
      await drag.moveBy(const Offset(32, 0));
      await t.pump();
      await drag.moveBy(const Offset(60, 0));
      await t.pump(const Duration(milliseconds: 150));
      await drag.cancel();
      await t.pumpAndSettle();
      expect(find.text('История прогресса'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      await t.pumpAndSettle();
      expect(t.binding.transientCallbackCount, 0);
    },
  );
}
