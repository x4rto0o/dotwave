import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ritm/store.dart';
import 'package:ritm/today.dart';

void main() {
  final monday = dayOf(DateTime.utc(2026, 12, 14));
  test(
    'Weekly goal grants XP once, respects undo, archive and future dates',
    () {
      final h = Habit(
        1,
        'Бег',
        3,
        monday,
        archived: true,
        schedule: [(from: monday, goal: 3, period: 1)],
      );
      h.history.addAll({monday: 2, monday + 1: 2, monday + 8: 3});
      Progression read() => Progression([h], monday + 7);
      expect(read().completed, 1);
      expect(read().xp, 25);
      h.history.remove(monday + 1);
      expect(read().xp, 0);
      h.history[monday + 1] = 1;
      expect(read().xp, 25);
    },
  );
  test('Milestones, day gaps and increasing XP thresholds', () {
    final h = Habit(1, 'Сон', 1, monday);
    for (int i = 0; i < 7; i++) {
      h.history[monday + i] = 1;
    }
    final p = Progression([h], monday + 7);
    expect(p.xp, 70 + 15 + 25 + 50);
    expect(p.level, 2);
    expect(p.remaining, 65);
    expect(p.unlocked, 3);
    h.history.remove(monday + 3);
    expect(Progression([h], monday + 7).xp, 60 + 15 + 25);
    expect(Progression.threshold(4), 375);
  });
  testWidgets('Reward breakdown and local registration validation', (t) async {
    await t.pumpWidget(
      MaterialApp(home: Scaffold(body: RewardCard(Progression([], monday)))),
    );
    await t.tap(find.text('Уровень 1'));
    await t.pumpAndSettle();
    expect(find.text('Первая точка'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await t.pumpWidget(const MaterialApp(home: AccountPage({}, null)));
    await t.pumpAndSettle();
    expect(find.text('Войти через Google'), findsNothing);
    await t.ensureVisible(find.text('Создать аккаунт'));
    await t.tap(find.text('Создать аккаунт'));
    await t.pumpAndSettle();
    expect(find.text('Имя от 2 символов, пароль от 8'), findsOneWidget);
  });
}
