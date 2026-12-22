part of 'today.dart';

class _WidgetPreview extends StatelessWidget {
  const _WidgetPreview(this.format, this.habits, this.style);
  final int format;
  final List<Habit> habits;
  final Map<String, dynamic> style;
  @override
  Widget build(BuildContext context) {
    final dark = switch (style['theme']) {
      'light' => false,
      'dark' => true,
      'system' => MediaQuery.platformBrightnessOf(context) == Brightness.dark,
      _ => Theme.of(context).brightness == Brightness.dark,
    };
    final text = dark ? Colors.white : Colors.black;
    final sample = habits.isEmpty
        ? [Habit(-1, 'Чтение', 3, nowDay)..history[nowDay] = 2]
        : habits;
    Widget row(Habit h) {
      final base = style['accent'] == true
          ? Theme.of(context).colorScheme.primary
          : Color(h.color);
      final tone = Color.lerp(
        base,
        dark ? Colors.white : Colors.black,
        dark ? .42 : .12,
      )!;
      final n = h.count(nowDay);
      final period = ['За день', 'За неделю', 'За месяц'][h.period];
      final title = Text(
        h.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: text, fontWeight: FontWeight.bold),
      );
      final caption = Text(
        style['streak'] == true ? '$period · ${h.streak(nowDay)}' : period,
        style: TextStyle(color: text, fontSize: 12),
      );
      final ring = SizedBox.square(
        dimension: 48,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(child: _Ring(n / h.goal, tone)),
            FittedBox(
              child: Text(
                '$n/${h.goal}',
                style: TextStyle(color: text, fontSize: 13),
              ),
            ),
          ],
        ),
      );
      final action = CircleAvatar(
        backgroundColor: tone,
        child: Icon(
          n >= h.goal ? Icons.done : Icons.add,
          color: tone.computeLuminance() > .179 ? Colors.black : Colors.white,
        ),
      );
      final trail = Wrap(
        spacing: 3,
        runSpacing: 3,
        children: [
          for (int j = 13; j >= 0; j--)
            Icon(
              Icons.circle,
              size: 8,
              color: h.count(h.previous(nowDay, j)) > 0
                  ? tone
                  : tone.withValues(alpha: .28),
            ),
        ],
      );
      return Container(
        margin: const EdgeInsets.only(bottom: 4),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: Color.lerp(
            dark ? const Color(0xff1c1c1e) : Colors.white,
            tone,
            style['background'] == 'tint' ? .1 : 0,
          )!.withValues(alpha: ((style['opacity'] ?? 100) as num) / 100),
        ),
        child: format == 0
            ? Column(
                children: [
                  Row(
                    children: [
                      habitGlyph(h.icon, tone, 22),
                      const SizedBox(width: 6),
                      Expanded(child: title),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [ring, action],
                  ),
                  caption,
                  if (style['history'] != false) trail,
                ],
              )
            : Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [title, caption],
                    ),
                  ),
                  if (style['history'] != false)
                    Expanded(flex: 2, child: trail),
                  ring,
                  const SizedBox(width: 6),
                  action,
                ],
              ),
      );
    }

    return Center(
      child: SizedBox(
        width: format == 0 ? 170 : 400,
        child: Column(
          children: [for (final h in sample.take(format == 2 ? 3 : 1)) row(h)],
        ),
      ),
    );
  }
}

class _WidgetEditor extends StatefulWidget {
  const _WidgetEditor(this.id, this.info, this.habits);
  final int id;
  final Map info;
  final List<Habit> habits;
  @override
  State<_WidgetEditor> createState() => _WidgetEditorState();
}

class _WidgetEditorState extends State<_WidgetEditor> {
  late final style = Map<String, dynamic>.from(widget.info['style']);
  late final ids = List<int>.from(widget.info['selected']);
  late int format = widget.info['limit'] == 1 ? 0 : 1;
  bool busy = false;
  String? error;
  Future<void> save() async {
    setState(() => busy = true);
    try {
      final ok = await widgets.invokeMethod<bool>('saveWidget', {
        'id': widget.id,
        'profile': widget.info['profile'],
        'style': style,
        'selected': ids,
      });
      if (ok != true) throw StateError('stale');
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(() {
          busy = false;
          error = 'Проверь выбор привычек и попробуй снова';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ordered = [
      for (final id in ids) ...widget.habits.where((h) => h.id == id),
      if (style['auto'] == true)
        ...widget.habits.where((h) => !ids.contains(h.id)),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Виджет')),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton(
            onPressed: busy || ids.isEmpty ? null : save,
            child: const Text('Применить'),
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _WidgetPreview(format, ordered, style),
            Wrap(
              alignment: WrapAlignment.center,
              children: [
                for (int i = 0; i < 3; i++)
                  ChoiceChip(
                    label: Text(['2×2', '4×1', '4×2'][i]),
                    selected: format == i,
                    onSelected: (_) => setState(() => format = i),
                  ),
              ],
            ),
            const Text('Пример. Размер и отступы зависят от рабочего стола.'),
            if (error != null)
              Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            _section([
              for (final e in {
                'theme': {
                  'app': 'Как в приложении',
                  'system': 'Системная',
                  'light': 'Светлая',
                  'dark': 'Тёмная',
                },
                'background': {'plain': 'Однотонный', 'tint': 'Цветной'},
              }.entries)
                ListTile(
                  title: Text(e.key == 'theme' ? 'Тема' : 'Фон'),
                  subtitle: Text(e.value[style[e.key]]!),
                  onTap: () async {
                    final v = await _choose(
                      context,
                      e.key == 'theme' ? 'Тема' : 'Фон',
                      e.value,
                      style[e.key],
                    );
                    if (v != null && mounted) setState(() => style[e.key] = v);
                  },
                ),
              ListTile(
                title: Text('Непрозрачность · ${style['opacity']}%'),
                subtitle: Slider(
                  min: 75,
                  max: 100,
                  divisions: 5,
                  value: (style['opacity'] as int).toDouble(),
                  onChanged: (v) =>
                      setState(() => style['opacity'] = v.round()),
                ),
              ),
              for (final e in {
                'auto': 'Автодополнение',
                'history': 'История',
                'streak': 'Серия',
                'accent': 'Общий акцент',
              }.entries)
                SwitchListTile(
                  title: Text(e.value),
                  subtitle: e.key == 'auto'
                      ? Text(
                          style['auto']
                              ? 'Добавлять при расширении'
                              : 'Только выбранные',
                        )
                      : null,
                  value: style[e.key],
                  onChanged: (v) => setState(() => style[e.key] = v),
                ),
            ]),
            const Text('Порядок привычек'),
            for (int i = 0; i < ids.length; i++)
              ListTile(
                title: Text(
                  widget.habits
                          .where((h) => h.id == ids[i])
                          .firstOrNull
                          ?.name ??
                      'Недоступна',
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Выше',
                      onPressed: i == 0
                          ? null
                          : () => setState(
                              () => ids.insert(i - 1, ids.removeAt(i)),
                            ),
                      icon: const Icon(Icons.arrow_upward),
                    ),
                    IconButton(
                      tooltip: 'Убрать',
                      onPressed: () => setState(() => ids.removeAt(i)),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
            for (final h in widget.habits.where((h) => !ids.contains(h.id)))
              ListTile(
                leading: const Icon(Icons.add),
                title: Text(h.name),
                onTap: ids.length >= 12
                    ? null
                    : () => setState(() => ids.add(h.id)),
              ),
          ],
        ),
      ),
    );
  }
}
