part of 'today.dart';

Future<int?> pickDay(BuildContext context, int d, int start) async {
  final v = await showDatePicker(
    context: context,
    initialDate: dateOf(d),
    firstDate: dateOf(start),
    lastDate: dateOf(nowDay),
    helpText: 'Выбери дату',
    cancelText: 'Назад',
    confirmText: 'Готово',
  );
  return v == null ? null : dayOf(v);
}

Future<int?> number(
  BuildContext context,
  int goal, {
  int limit = 999,
  String? unit,
}) {
  var n = goal;
  return showDialog<int>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => AlertDialog(
        title: Text(unit == null ? 'Сколько раз?' : 'От 0 до $limit $unit'),
        content: TextFormField(
          initialValue: '$goal',
          autofocus: true,
          keyboardType: TextInputType.number,
          maxLength: 3,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          onChanged: (v) => set(() => n = int.tryParse(v) ?? 0),
        ),
        actions: [
          TextButton(
            onPressed: n > limit || (unit == null && n == 0)
                ? null
                : () => Navigator.pop(ctx, n),
            child: const Text('Готово'),
          ),
        ],
      ),
    ),
  );
}

Future<bool> confirm(
  BuildContext c,
  String title,
  String body, {
  String yes = 'Продолжить',
}) async =>
    await showDialog<bool>(
      context: c,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(yes),
          ),
        ],
      ),
    ) ??
    false;
Future<int?> pickMinute(BuildContext c, int m) async {
  final time = await showTimePicker(
    context: c,
    initialTime: TimeOfDay(hour: m ~/ 60, minute: m % 60),
    helpText: 'Время',
    cancelText: 'Назад',
    confirmText: 'Готово',
    builder: (ctx, w) => MediaQuery(
      data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
      child: w!,
    ),
  );
  return time == null ? null : time.hour * 60 + time.minute;
}

String alarmLabel(String raw) {
  if (raw.isEmpty) return 'Выключено';
  final parts = raw.split(':');
  return '${clock(int.parse(parts.first))} · ${parts.last == "1234567" ? "Каждый день" : parts.last.split("").map((s) => weekdays[int.parse(s) - 1]).join(" ")}';
}

extension _ActionsRitm on _TodayState {
  Future<void> menu(Habit h) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: habitLabel(h, style: Theme.of(ctx).textTheme.titleLarge),
              ),
              for (final pair in const [
                ('Добавить выполнение', Icons.add_task),
                ('Дневник', Icons.menu_book_outlined),
                ('Изменить', Icons.edit_outlined),
                ('Напоминание', Icons.alarm),
                ('Цвет и значок', Icons.palette_outlined),
                ('Копировать цвет', Icons.colorize),
                ('Дублировать', Icons.copy),
                ('Поделиться', Icons.share_outlined),
                ('В архив', Icons.archive_outlined),
                ('Удалить', Icons.delete_outline),
              ])
                ListTile(
                  leading: Icon(pair.$2),
                  title: Text(pair.$1),
                  onTap: () => Navigator.pop(ctx, pair.$1),
                ),
            ],
          ),
        ),
      ),
    );
    if (!mounted) return;
    switch (action) {
      case 'Добавить выполнение':
        await logDialog(h);
      case 'Дневник':
        paint(() {
          historyPage = 0;
          details = h.id;
          month = boundary(today, 2);
        });
      case 'Изменить':
        await rename(h);
      case 'Цвет и значок':
        await style(h);
      case 'Напоминание':
        await reminder(h);
      case 'Копировать цвет':
        final dest = await showDialog<Habit>(
          context: context,
          builder: (ctx) => SimpleDialog(
            title: const Text('Применить цвет к…'),
            children: [
              if (active.length == 1)
                const ListTile(title: Text('Сначала создай ещё одну привычку')),
              for (final v in active)
                if (v != h)
                  ListTile(
                    title: habitLabel(v),
                    onTap: () => Navigator.pop(ctx, v),
                  ),
            ],
          ),
        );
        if (dest != null) {
          await update(() => db.restyle(dest.id, h.color, dest.icon));
        }
      case 'Дублировать':
        await update(() => db.duplicate(h));
      case 'Поделиться':
        await share(h);
      case 'В архив':
        await update(
          () => db.patch(h, {'archived': 1}),
          () => update(() => db.patch(h, {'archived': 0})),
        );
      case 'Удалить':
        await erase(h);
    }
  }

  Future<void> erase(Habit h) async {
    if (await confirm(
      context,
      'Удалить «${h.name}»?',
      'Будут удалены все отметки и заметки. Чтобы сохранить историю, выбери архив.',
      yes: 'Удалить',
    )) {
      await update(() => db.removeHabit(h));
    }
  }

  Future<void> rename(Habit h) async {
    final extras = {...h.extras};
    var name = h.name, n = h.rules.last.goal, p = h.rules.last.period;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          scrollable: true,
          title: const Text('Изменить привычку'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                initialValue: name,
                maxLength: 35,
                decoration: const InputDecoration(labelText: 'Название'),
                onChanged: (v) => set(() => name = v.trim()),
              ),
              for (final key in [
                'description',
                'category',
                if (extras.containsKey('unit')) 'unit',
              ])
                TextFormField(
                  initialValue: extras[key],
                  maxLength: key == 'description'
                      ? 180
                      : key == 'category'
                      ? 32
                      : 12,
                  decoration: InputDecoration(
                    labelText: key == 'description'
                        ? 'Описание'
                        : key == 'category'
                        ? 'Категория'
                        : 'Единица',
                  ),
                  onChanged: (v) {
                    if (v.trim().isEmpty) {
                      extras.remove(key);
                    } else {
                      extras[key] = v.trim();
                    }
                  },
                ),
              Wrap(
                children: [
                  for (int i = 0; i < 3; i++)
                    ChoiceChip(
                      label: Text(periods[i]),
                      selected: p == i,
                      onSelected: (_) => set(() => p = i),
                    ),
                ],
              ),
              TextButton(
                onPressed: () async {
                  final v = await number(ctx, n);
                  if (v != null && ctx.mounted) set(() => n = v);
                },
                child: Text('Количество · $n'),
              ),
              if (h.events.isNotEmpty)
                Text(
                  'Новая цель начнёт действовать с ${full(h.last(today) + 1)}. Прошлые отметки сохранятся.',
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Назад'),
            ),
            FilledButton(
              onPressed: name.isEmpty ? null : () => Navigator.pop(ctx, true),
              child: const Text('Сохранить'),
            ),
          ],
        ),
      ),
    );
    if (ok == true) await update(() => db.revise(h, name, n, p, extras));
  }

  Future<void> reorder() async {
    final list = active;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Порядок привычек'),
          content: SizedBox(
            width: 360,
            child: ListView(
              shrinkWrap: true,
              children: [
                for (int i = 0; i < list.length; i++)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: habitLabel(list[i]),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final delta in [-1, 1])
                          IconButton(
                            onPressed: i + delta < 0 || i + delta >= list.length
                                ? null
                                : () => set(
                                    () => list.insert(
                                      i + delta,
                                      list.removeAt(i),
                                    ),
                                  ),
                            icon: Icon(
                              delta < 0
                                  ? Icons.arrow_upward
                                  : Icons.arrow_downward,
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Назад'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(ctx);
                update(() => db.order(list));
              },
              child: const Text('Сохранить'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> reminder(Habit? h) async {
    final raw = h?.alarm ?? prefs['general'] ?? '';
    var time = raw.isEmpty ? 540 : int.parse(raw.split(':').first);
    final days = (raw.isEmpty ? '1234567' : raw.split(':').last)
        .split('')
        .map(int.parse)
        .toSet();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          scrollable: true,
          title: Text(h?.name ?? 'Общее напоминание'),
          content: Column(
            children: [
              TextButton.icon(
                icon: const Icon(Icons.schedule),
                label: Text(
                  clock(time),
                  style: Theme.of(ctx).textTheme.headlineMedium,
                ),
                onPressed: () async {
                  final t = await pickMinute(ctx, time);
                  if (t != null && ctx.mounted) set(() => time = t);
                },
              ),
              Wrap(
                spacing: 4,
                children: [
                  for (var i = 1; i <= 7; i++)
                    FilterChip(
                      label: Text(weekdays[i - 1]),
                      selected: days.contains(i),
                      onSelected: (on) => set(() {
                        if (on) {
                          days.add(i);
                        } else {
                          days.remove(i);
                        }
                      }),
                    ),
                ],
              ),
              const Text(
                'Если цель уже достигнута, уведомление не придёт. Android может задержать доставку.',
              ),
            ],
          ),
          actions: [
            if (raw.isNotEmpty)
              TextButton(
                onPressed: () => Navigator.pop(ctx, ''),
                child: const Text('Выключить'),
              ),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Назад'),
            ),
            FilledButton(
              onPressed: days.isEmpty
                  ? null
                  : () => Navigator.pop(
                      ctx,
                      '$time:${(days.toList()..sort()).join()}',
                    ),
              child: const Text('Сохранить'),
            ),
          ],
        ),
      ),
    );
    if (result == null) return;
    if (result.isNotEmpty &&
        await widgets.invokeMethod<bool>('permission') != true) {
      toast('Разреши уведомления в настройках Android');
      return;
    }
    await update(
      () => h == null
          ? db.preference('general', result)
          : db.patch(h, {'alarm': result}),
    );
  }

  Future<void> logDialog(Habit h, {RowData? entry, int? date}) async {
    var start = entry?['day'] as int? ?? date ?? today, end = start;
    final time = DateTime.now();
    int? minute = entry == null
        ? time.hour * 60 + time.minute
        : entry['minute'] as int?;
    final note = TextEditingController(text: entry?['note'] as String?);
    final previous = h.events.where((e) => e['note'] != '').firstOrNull;
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          scrollable: true,
          title: Text(
            entry == null ? 'Добавить выполнение' : 'Изменить запись',
          ),
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (entry == null) ...[
                TextButton(
                  onPressed: () async {
                    final d = await pickDay(ctx, start, h.start);
                    if (d != null && ctx.mounted) {
                      set(() {
                        start = d;
                        end = d;
                      });
                    }
                  },
                  child: Text('Дата · ${full(start)}'),
                ),
                TextButton(
                  onPressed: () async {
                    final d = await pickDay(ctx, end, start);
                    if (d != null && ctx.mounted) set(() => end = d);
                  },
                  child: Text(
                    end == start ? 'Выбрать диапазон' : 'По ${full(end)}',
                  ),
                ),
                if (end > start)
                  Text(
                    'Дней · ${end - start + 1}. По одной отметке за день до достижения цели периода.',
                  ),
              ] else
                Text(full(start)),
              TextButton(
                onPressed: () async {
                  final v = await pickMinute(ctx, minute ?? 720);
                  if (v != null && ctx.mounted) set(() => minute = v);
                },
                child: Text(minute == null ? 'Указать время' : clock(minute!)),
              ),
              TextField(
                controller: note,
                decoration: const InputDecoration(labelText: 'Заметка'),
                maxLength: 1000,
                maxLines: 3,
              ),
              if (previous != null && entry == null)
                TextButton(
                  onPressed: () => note.text = previous['note'] as String,
                  child: const Text('Повторить заметку'),
                ),
            ],
          ),
          actions: [
            if (entry != null)
              TextButton(
                onPressed: () => Navigator.pop(ctx, 'remove'),
                child: const Text('Удалить'),
              ),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Назад'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, 'save'),
              child: const Text('Сохранить'),
            ),
          ],
        ),
      ),
    );
    if (result == null || !mounted) return;
    if (entry != null) {
      if (result == 'remove' &&
          !await confirm(
            context,
            'Удалить запись?',
            'Отметка и заметка за ${full(start)} будут удалены.',
            yes: 'Удалить',
          )) {
        return;
      }
      await update(
        () => db.modify(
          entry,
          result == 'remove' ? null : note.text.trim(),
          minute,
        ),
      );
    } else {
      if (end - start >= 31 &&
          !await confirm(
            context,
            'Заполнить диапазон?',
            'До ${end - start + 1} отметок с одной заметкой.',
          )) {
        return;
      }
      int? count;
      await update(() async {
        count = await db.range(h, start, end, minute!, note.text.trim());
      });
      if (count != null) {
        toast(
          count == 0 ? 'Цель уже достигнута' : 'Добавлено отметок · $count',
        );
      }
    }
  }

  Widget journal(Habit h) {
    final events = h.events
        .where((e) => boundary(e['day'] as int, 2) == month)
        .toList();
    return ListView(
      key: ValueKey(h.id),
      padding: const EdgeInsets.all(16),
      children: [
        card(h, today, journalView: true),
        if (h.extras.containsKey('description')) Text(h.extras['description']!),
        Wrap(
          spacing: 6,
          children: [
            for (final k in ['category', 'unit', 'quit'])
              if (h.extras.containsKey(k))
                Chip(label: Text(k == 'quit' ? 'Бросить' : h.extras[k]!)),
          ],
        ),
        Text(
          'Цель · ${h.goal} / ${periods[h.period].toLowerCase()}    Всего · ${h.events.length}',
        ),
        if (h.rules.last.from > today)
          Text(
            'С ${full(h.rules.last.from)} · ${h.rules.last.goal} / ${periods[h.rules.last.period]}',
          ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Напоминание'),
          subtitle: Text(alarmLabel(h.alarm)),
          trailing: const Icon(Icons.alarm),
          onTap: () => reminder(h),
        ),
        FilledButton.icon(
          onPressed: () => logDialog(h),
          icon: const Icon(Icons.add),
          label: const Text('Добавить выполнение'),
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            IconButton(
              onPressed: month <= boundary(h.start, 2)
                  ? null
                  : () => paint(() => month = boundary(month, 2, -1)),
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: TextButton(
                onPressed: () async {
                  final d = await pickDay(
                    context,
                    math.max(month, h.start),
                    h.start,
                  );
                  if (d != null) paint(() => month = boundary(d, 2));
                },
                child: Text('${monthTitle(month)} · ${events.length}'),
              ),
            ),
            IconButton(
              onPressed: month >= boundary(today, 2)
                  ? null
                  : () => paint(() => month = boundary(month, 2, 1)),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                AnimatedSize(
                  alignment: Alignment.topCenter,
                  duration: _motionTime(context, 240),
                  curve: _settle,
                  child: _Swap(month, calendar(h, month)),
                ),
                TextButton(
                  onPressed: () => paint(() => month = boundary(today, 2)),
                  child: const Text('Сегодня'),
                ),
                const Text(
                  'Удерживайте день, чтобы добавить заметку',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
        ListTile(
          title: const Text('Заметки'),
          trailing: IconButton(
            icon: const Icon(Icons.add_comment_outlined),
            onPressed: () =>
                dayNote(h, math.min(today, boundary(month, 2, 1) - 1)),
          ),
        ),
        for (int d = boundary(month, 2, 1) - 1; d >= month; d--)
          if (h.extras.containsKey('note$d'))
            ListTile(
              title: Text(h.extras['note$d']!),
              subtitle: Text(full(d)),
              onTap: () => dayNote(h, d),
            ),
        if (events.isEmpty)
          const Center(child: Text('В этом месяце пока нет записей')),
        for (final e in events)
          ListTile(
            leading: Text(
              '${dateOf(e['day'] as int).day}',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            title: Text(e['note'] == '' ? 'Выполнено' : e['note'] as String),
            subtitle: Text(
              e['minute'] == null ? 'Без времени' : clock(e['minute'] as int),
            ),
            trailing: const Icon(Icons.edit_outlined),
            onTap: () => logDialog(h, entry: e),
          ),
      ],
    );
  }
}

String monthTitle(int day) {
  final d = dateOf(day);
  return '${['Январь', 'Февраль', 'Март', 'Апрель', 'Май', 'Июнь', 'Июль', 'Август', 'Сентябрь', 'Октябрь', 'Ноябрь', 'Декабрь'][d.month - 1]} ${d.year}';
}
