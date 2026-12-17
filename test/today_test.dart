import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ritm/store.dart';
import 'package:ritm/today.dart';
import 'package:sqflite/sqflite.dart';

class MemoryStore implements Store {
  final habits = <Habit>[];
  @override
  Database get db => throw UnsupportedError('in memory');
  @override
  Future<List<Habit>> read() async => habits;
  @override
  Future<void> add(
    String name,
    int goal, {
    int color = 0xff14694f,
    String icon = '🌱',
    int period = 0,
    int? start,
    Map<String, String> extras = const {},
    String alarm = '',
  }) async {
    habits.add(
      Habit(1, name, goal, dayOf(DateTime.now()), color: color, icon: icon),
    );
  }

  @override
  Future<void> restyle(int id, int color, String icon) async {
    final old = habits.single;
    habits[0] = Habit(
      id,
      old.name,
      old.goal,
      old.start,
      color: color,
      icon: icon,
    )..history.addAll(old.history);
  }

  @override
  Future<void> set(Habit habit, int day, int value) async {
    habit.history[day] = value;
  }
}

void main() {
  testWidgets('Create, mark and undo at phone width', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: Today(MemoryStore())));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Создать привычку'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Прогулка');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Добавить'));
    await tester.pumpAndSettle();
    expect(find.text('Прогулка'), findsOneWidget);
    final cardColor = tester.widget<Card>(find.byType(Card).first).color;
    Color? buttonColor(String label) => tester
        .widget<IconButton>(
          find.widgetWithIcon(
            IconButton,
            label == 'Отметить' ? Icons.done_rounded : Icons.done_all_rounded,
          ),
        )
        .style!
        .backgroundColor!
        .resolve({});
    final before = buttonColor('Отметить');
    await tester.tap(find.byTooltip('Отметить'));
    await tester.pumpAndSettle();
    expect(find.text('1 из 1'), findsOneWidget);
    expect(tester.widget<Card>(find.byType(Card).first).color, cardColor);
    expect(buttonColor('Снять отметку'), before);
    await tester.tap(find.text('Отменить'));
    await tester.pumpAndSettle();
    expect(find.text('0 из 1'), findsOneWidget);
  });
}
