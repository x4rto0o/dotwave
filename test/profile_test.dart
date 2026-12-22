import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ritm/main.dart' show design;
import 'package:ritm/store.dart';
import 'package:ritm/today.dart';
import 'package:sqflite/sqflite.dart';

import 'today_test.dart' show MemoryStore;

class _Prefs extends Fake implements Database {
  final values = <String, String>{};
  @override
  String get path => '/missing/test.db';
  @override
  dynamic noSuchMethod(Invocation i) {
    if (i.memberName == #query) {
      return Future.value(<RowData>[
        for (final e in values.entries) {'k': e.key, 'v': e.value},
      ]);
    }
    if (i.memberName == #insert) {
      final v = i.positionalArguments[1] as RowData;
      values[v['k'] as String] = v['v'] as String;
      return Future.value(1);
    }
    return super.noSuchMethod(i);
  }
}

class _Local extends MemoryStore {
  @override
  final _Prefs db = _Prefs();
}

void main() {
  test('Legacy defaults, graphemes, damaged records and revoked badge', () {
    expect(LocalProfile.read(null).name, '');
    expect(LocalProfile.read('{broken').name, '');
    expect(LocalProfile.read('{"v":1,"photo":"../secret"}').photo, '');
    final p = LocalProfile()
      ..name = '  ${"👨‍👩‍👧‍👦" * 33}'
      ..focus = '  '
      ..hidden = ['focus']
      ..pins = ['Первая точка']
      ..badge = 'Первая точка';
    final copy = LocalProfile.read(p.encode());
    expect(copy.name.characters.length, 32);
    expect(copy.focus, '');
    expect(copy.hidden, ['focus']);
    final habit = Habit(1, 'Вода', 1, nowDay)..history[nowDay] = 1;
    expect(copy.earned(Progression([habit], nowDay)).length, 1);
    habit.history.clear();
    expect(copy.earned(Progression([habit], nowDay)), isEmpty);
  });
  Future<void> tap(WidgetTester t, String label) async {
    final f = find.text(label).first;
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  Future<void> start(
    WidgetTester t,
    _Local s, {
    double scale = 1,
    bool dark = false,
  }) async {
    t.view.physicalSize = const Size(320, 840);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        key: ObjectKey(s),
        theme: design(
          dark ? Brightness.dark : Brightness.light,
          const Color(0xff00ff00),
          dark,
        ),
        home: MediaQuery(
          data: MediaQueryData.fromView(t.view).copyWith(
            textScaler: TextScaler.linear(scale),
            disableAnimations: true,
          ),
          child: Today(s),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Настройки'));
    await t.pumpAndSettle();
  }

  testWidgets('Cancel and save separately from login, restore after restart', (
    t,
  ) async {
    final s = _Local();
    await start(t, s);
    await tap(t, 'Мой профиль');
    await tap(t, 'Изменить');
    await t.enterText(find.byType(TextFormField).first, 'Лена');
    await t.pumpAndSettle();
    await tap(t, 'Отмена');
    expect(s.db.values, isEmpty);
    await tap(t, 'Изменить');
    await t.enterText(find.byType(TextFormField).first, '  Лена  ');
    await t.pumpAndSettle();
    await tap(t, 'Готово');
    expect(LocalProfile.read(s.db.values[LocalProfile.key]).name, 'Лена');
    await t.pumpWidget(const SizedBox());
    await t.pumpAndSettle();
    await start(t, s);
    expect(find.text('Лена'), findsOneWidget);
  });
  testWidgets(
    'Large type, AMOLED, hidden blocks, missing file and guest switch during picker',
    (t) async {
      final s = _Local();
      s.db.values[LocalProfile.key] =
          (LocalProfile()
                ..name = 'Маша'
                ..photo = '${"a" * 32}.png'
                ..hidden = ['focus'])
              .encode();
      final reply = Completer<Object?>();
      final messenger = t.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        widgets,
        (c) async => c.method == 'profilePhoto' ? reply.future : null,
      );
      addTearDown(() => messenger.setMockMethodCallHandler(widgets, null));
      await start(t, s, scale: 2, dark: true);
      await tap(t, 'Маша');
      expect(find.text('Фокус недели'), findsNothing);
      await tap(t, 'Изменить');
      await t.scrollUntilVisible(
        find.text('Заменить фото'),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await tap(t, 'Заменить фото');
      final other = _Local();
      await start(t, other);
      reply.complete(null);
      await t.pumpAndSettle();
      expect(find.text('Мой профиль'), findsOneWidget);
      expect(other.db.values, isEmpty);
    },
  );
}
