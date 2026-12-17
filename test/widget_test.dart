import 'package:flutter_test/flutter_test.dart';
import 'package:ritm/store.dart';

void main() {
  test('Leap day and year boundary', () {
    expect(dayOf(DateTime(2024, 3, 1)) - dayOf(DateTime(2024, 2, 28)), 2);
    expect(dayOf(DateTime(2027)) - dayOf(DateTime(2026, 12, 31, 23, 59)), 1);
  });
  test('Unfinished today preserves yesterday, edits recompute streak', () {
    final h = Habit(1, 'Вода', 4, 10);
    h.history.addAll({10: 4, 11: 4, 12: 3});
    expect(h.streak(12), 2);
    expect(h.streak(13), 0);
    h.history[12] = 4;
    expect(h.streak(12), 3);
    h.history.remove(11);
    expect(h.streak(12), 1);
  });
  test('First day is empty', () {
    final h = Habit(1, 'Прогулка', 1, 5);
    expect(h.streak(5), 0);
    expect(h.count(5), 0);
  });
}
