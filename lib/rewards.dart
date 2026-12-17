part of 'today.dart';

class Medal {
  final String title, description;
  final IconData icon;
  final int value, goal, bonus;
  const Medal(
    this.title,
    this.description,
    this.icon,
    this.value,
    this.goal,
    this.bonus,
  );
  bool get won => value >= goal;
}

class Progression {
  final List<Medal> medals;
  final int completed;
  Progression._(this.completed, this.medals);
  late final int bonus = medals
      .where((m) => m.won)
      .fold(0, (n, m) => n + m.bonus);
  late final int xp = completed * 10 + bonus;
  int get unlocked => medals.where((m) => m.won).length;
  // Reconstruct from the actual log, including archived habits and schedule changes.
  factory Progression(Iterable<Habit> habits, int today) {
    int count = 0, streak = 0, variety = 0;
    final dates = <int>{};
    for (final habit in habits) {
      final totals = <int, int>{};
      for (final e in habit.history.entries) {
        if (e.value <= 0 || e.key > today || e.key < habit.start) continue;
        dates.add(e.key);
        final start = habit.first(e.key);
        totals[start] = (totals[start] ?? 0) + e.value;
      }
      final goals =
          totals.keys
              .where((day) => totals[day]! >= habit.rule(day).goal)
              .toList()
            ..sort();
      if (goals.isNotEmpty) variety++;
      count += goals.length;
      int? last, period;
      int run = 0;
      for (final d in goals) {
        final kind = habit.rule(d).period;
        run = (last == d - 1 && period == kind) ? run + 1 : 1;
        streak = math.max(streak, run);
        last = habit.last(d);
        period = kind;
      }
    }
    return Progression._(count, [
      Medal(
        'Первая точка',
        'Выполнить первую цель',
        Icons.auto_awesome_outlined,
        count,
        1,
        15,
      ),
      Medal(
        'В ритме',
        'Три периода подряд у одной привычки',
        Icons.waves_rounded,
        streak,
        3,
        25,
      ),
      Medal(
        'Три грани',
        'Выполнить цели трёх разных привычек',
        Icons.category_outlined,
        variety,
        3,
        30,
      ),
      Medal(
        'На волне',
        'Семь периодов подряд',
        Icons.local_fire_department_outlined,
        streak,
        7,
        50,
      ),
      Medal(
        'Созвездие',
        'Выполнить 25 целей',
        Icons.star_border_rounded,
        count,
        25,
        60,
      ),
      Medal(
        'Месяц движения',
        'Оставить отметки в 30 разных днях',
        Icons.calendar_month_outlined,
        dates.length,
        30,
        100,
      ),
      Medal(
        'Большая волна',
        '30 периодов подряд',
        Icons.tsunami_outlined,
        streak,
        30,
        150,
      ),
      Medal(
        'Сотня',
        'Выполнить 100 целей',
        Icons.emoji_events_outlined,
        count,
        100,
        200,
      ),
      Medal(
        'Мастерство',
        '100 периодов подряд',
        Icons.diamond_outlined,
        streak,
        100,
        300,
      ),
      Medal(
        'Год в точках',
        'Оставить отметки в 365 разных днях',
        Icons.workspace_premium_outlined,
        dates.length,
        365,
        500,
      ),
    ]);
  }
  static int threshold(int level) =>
      100 * (level - 1) + 25 * (level - 1) * (level - 2) ~/ 2;
  late final int level = (() {
    int n = 1;
    while (xp >= threshold(n + 1)) {
      n++;
    }
    return n;
  })();
  int get remaining => threshold(level + 1) - xp;
  double get fraction =>
      (xp - threshold(level)) / (threshold(level + 1) - threshold(level));
}

class RewardCard extends StatelessWidget {
  const RewardCard(this.progress, {super.key, this.details = false});
  final Progression progress;
  final bool details;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final accent = colors.primary;
    final p = progress;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: details
            ? null
            : () => Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (_) => RewardPage(p)),
              ),
        child: _Sheen(
          radius: 16,
          tint: accent,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: colors.surfaceContainerHighest,
                      child: Icon(Icons.emoji_events_outlined, color: accent),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Уровень ${p.level}',
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            'Достижения · ${p.unlocked} из ${p.medals.length}',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    if (!details) const Icon(Icons.chevron_right),
                  ],
                ),
                const SizedBox(height: 16),
                TweenAnimationBuilder<double>(
                  tween: Tween(
                    begin: MediaQuery.disableAnimationsOf(context)
                        ? p.fraction
                        : 0.0,
                    end: p.fraction,
                  ),
                  curve: _settle,
                  duration: _motionTime(context, 480),
                  builder: (_, value, _) => LinearProgressIndicator(
                    value: value,
                    borderRadius: BorderRadius.circular(12),
                    minHeight: 9,
                    backgroundColor: colors.surfaceContainerHighest,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 10,
                  children: [
                    Text(
                      '${p.xp} XP',
                      style: TextStyle(
                        color: accent,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      'Ещё ${p.remaining} XP до уровня ${p.level + 1}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class RewardPage extends StatelessWidget {
  const RewardPage(this.progress, {super.key});
  final Progression progress;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Достижения')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            RewardCard(progress, details: true),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                'Выполнено целей · ${progress.completed} × 10 XP\nБонусы за награды · ${progress.bonus} XP',
                style: theme.textTheme.titleMedium,
              ),
            ),
            for (final m in progress.medals)
              Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  leading: CircleAvatar(
                    backgroundColor: m.won
                        ? c.primary
                        : c.surfaceContainerHighest,
                    child: Icon(
                      m.icon,
                      color: m.won ? c.onPrimary : c.onSurfaceVariant,
                    ),
                  ),
                  title: Text(
                    m.title,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(m.description),
                      const SizedBox(height: 5),
                      if (!m.won)
                        LinearProgressIndicator(
                          value: m.value / m.goal,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      Text(
                        m.won ? 'Получено' : '${m.value} из ${m.goal}',
                        style: theme.textTheme.labelSmall,
                      ),
                    ],
                  ),
                  trailing: Text(
                    '+${m.bonus} XP',
                    style: TextStyle(
                      color: m.won ? c.primary : c.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text(
                'За каждую достигнутую цель начисляется 10 XP один раз за её период. Архив сохраняет опыт. При исправлении или удалении записей опыт и награды пересчитываются. Первый уровень требует 100 XP для перехода, каждый следующий — на 25 XP больше.',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
