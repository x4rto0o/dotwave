part of 'today.dart';

extension _Reports on _TodayState {
  Widget analytics() {
    final habits = active
        .where((h) => filter == null || h.id == filter)
        .toList();
    final start = window == 0 ? 0 : today - window + 1;
    final bars = <String, int>{}, top = <int, int>{};
    if (group == 'По дням недели') {
      for (final s in weekdays) {
        bars[s] = 0;
      }
    }
    if (group == 'По часам') {
      for (int i = 0; i < 24; i++) {
        bars[clock(i * 60)] = 0;
      }
    }
    if (group == 'По дням' && window > 0) {
      for (var d = today; d >= start; d--) {
        bars[full(d)] = 0;
      }
    }
    var total = 0, unknown = 0, goals = 0;
    final byDate = <int, int>{};
    for (final h in habits) {
      top[h.id] = 0;
      final met = <int>{};
      for (final e in h.events) {
        final day = e['day'] as int;
        if (day < start || day > today) continue;
        total++;
        top[h.id] = top[h.id]! + 1;
        if (h.count(day) >= h.rule(day).goal) met.add(h.first(day));
        final minute = e['minute'] as int?;
        if (group == 'По часам' && minute == null) {
          unknown++;
          continue;
        }
        if (group == 'По дням недели' || group == 'По часам') {
          final k = group == 'По часам'
              ? clock(minute! ~/ 60 * 60)
              : weekdays[dateOf(day).weekday - 1];
          bars[k] = bars[k]! + 1;
        } else {
          final k = group == 'По месяцам'
              ? boundary(day, 2)
              : group == 'По годам'
              ? dayOf(DateTime.utc(dateOf(day).year))
              : day;
          byDate.update(k, (v) => v + 1, ifAbsent: () => 1);
        }
      }
      goals += met.length;
    }
    for (final d in byDate.keys.toList()..sort((a, b) => b.compareTo(a))) {
      bars[group == 'По годам'
              ? dateOf(d).year.toString()
              : group == 'По месяцам'
              ? monthTitle(d)
              : full(d)] =
          byDate[d]!;
    }
    final peak = bars.values.fold<int>(1, math.max);
    habits.sort((a, b) => top[b.id]!.compareTo(top[a.id]!));
    Widget bar(String title, int v, int max, Color color) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(flex: 4, child: Text(title)),
          Expanded(
            flex: 5,
            child: LinearProgressIndicator(
              value: v / max,
              color: color,
              minHeight: 9,
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          SizedBox(width: 44, child: Text('$v', textAlign: TextAlign.end)),
        ],
      ),
    );
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        RewardCard(progress),
        const SizedBox(height: 8),
        DropdownButton<int>(
          isExpanded: true,
          value: filter ?? 0,
          items: [
            const DropdownMenuItem(
              value: 0,
              child: Text('Все активные привычки'),
            ),
            for (final h in active)
              DropdownMenuItem(value: h.id, child: habitLabel(h)),
          ],
          onChanged: (v) => paint(() => filter = v == 0 ? null : v),
        ),
        Wrap(
          spacing: 6,
          children: [
            for (final n in [7, 30, 365, 0])
              ChoiceChip(
                label: Text(n == 0 ? 'Всё время' : '$n дн.'),
                selected: window == n,
                onSelected: (_) => paint(() => window = n),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$total', style: Theme.of(context).textTheme.displaySmall),
                const Text('Отметки за выбранный период'),
                Text('Достигнуто целей · $goals'),
                if (total == 0)
                  const Text(
                    'За этот период ещё нет отметок. Попробуй выбрать другой период.',
                  ),
              ],
            ),
          ),
        ),
        Text('Рейтинг привычек', style: Theme.of(context).textTheme.titleLarge),
        if (habits.isEmpty)
          const Text('Создай первую привычку для сбора статистики'),
        for (final h in habits)
          bar(
            h.icon.startsWith('v:') ? h.name : '${h.icon} ${h.name}',
            top[h.id]!,
            math.max(1, top[habits.first.id]!),
            habitAccent(h, Theme.of(context).colorScheme),
          ),
        DropdownButton<String>(
          value: group,
          isExpanded: true,
          items: [
            for (final g in [
              'По дням',
              'По дням недели',
              'По месяцам',
              'По годам',
              'По часам',
            ])
              DropdownMenuItem(value: g, child: Text(g)),
          ],
          onChanged: (v) => paint(() => group = v!),
        ),
        for (final b in bars.entries)
          bar(b.key, b.value, peak, Theme.of(context).colorScheme.primary),
        if (unknown > 0) Text('Без времени · $unknown'),
        const SizedBox(height: 20),
        Text(
          'Достижения за всё время',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        for (final h in habits)
          ListTile(
            leading: Icon(Icons.emoji_events_outlined, color: Color(h.color)),
            title: Text(h.name),
            subtitle: Text(
              'Лучшая серия · ${h.best} периодов\n${[1, 3, 7, 14, 30, 60, 100, 365].where((n) => h.best >= n).map((n) => "★ $n").join("  ")}',
            ),
            trailing: IconButton(
              icon: const Icon(Icons.share_outlined),
              onPressed: () => share(h),
            ),
          ),
      ],
    );
  }

  Future<void> share(Habit h) async {
    final story = await showDialog<bool>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Формат картинки'),
        children: [
          for (final s in [false, true])
            ListTile(
              title: Text(s ? 'История · 9×16' : 'Публикация · 1×1'),
              onTap: () => Navigator.pop(ctx, s),
            ),
        ],
      ),
    );
    if (story == null) return;
    final height = story ? 1920 : 1080;
    final recorder = ui.PictureRecorder();
    final c = Canvas(recorder);
    c.drawColor(paper, BlendMode.src);
    c.translate(0, (height - 1080) / 2);
    final color = Color(h.color);
    void line(String s, double y, double size, Color tint) {
      final p = TextPainter(
        text: TextSpan(
          text: s,
          style: TextStyle(
            color: tint,
            fontSize: size,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 2,
        ellipsis: '…',
      )..layout(maxWidth: 920);
      p.paint(c, Offset(80, y));
      p.dispose();
    }

    line('DOTWAVE    /    ${full(today)}', 74, 34, ink);
    line(
      h.icon.startsWith('v:') ? h.name : '${h.icon} ${h.name}',
      170,
      62,
      color,
    );
    line('Серия · ${h.streak(today)} ${units[h.period]}', 360, 60, ink);
    for (var i = 0; i < 70; i++) {
      final d = h.previous(today, 69 - i);
      final rect = Rect.fromLTWH(
        80 + (i % 14) * 66,
        490 + (i ~/ 14) * 66,
        56,
        56,
      );
      c.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(11)),
        Paint()
          ..color = Color.lerp(
            const Color(0xffe1e6e1),
            color,
            (h.count(d) / h.rule(d).goal).clamp(0, 1),
          )!,
      );
    }
    line('Отметок · ${h.events.length}     Рекорд · ${h.best}', 890, 40, ink);
    final image = await recorder.endRecording().toImage(1080, height);
    final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!
        .buffer
        .asUint8List();
    image.dispose();
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Image.memory(bytes, fit: BoxFit.contain),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Назад'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Поделиться'),
          ),
        ],
      ),
    );
    if (ok == true) {
      try {
        await widgets.invokeMethod('share', bytes);
      } on PlatformException {
        toast('Не удалось открыть меню отправки');
      }
    }
  }
}
