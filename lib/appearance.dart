part of 'today.dart';

Future<String?> _choose(
  BuildContext context,
  String title,
  Map<String, String> labels,
  String? current,
) => showModalBottomSheet<String>(
  context: context,
  showDragHandle: true,
  useSafeArea: true,
  builder: (ctx) => SafeArea(
    child: ListView(
      shrinkWrap: true,
      children: [
        ListTile(title: Text(title, style: Theme.of(ctx).textTheme.titleLarge)),
        for (final e in labels.entries)
          ListTile(
            title: Text(e.value),
            selected: current == e.key,
            trailing: current == e.key ? const Icon(Icons.check) : null,
            onTap: () => Navigator.pop(ctx, e.key),
          ),
      ],
    ),
  ),
);

Widget _section(List<Widget> tiles) => Card(
  child: Column(
    children: [
      for (int i = 0; i < tiles.length; i++) ...[
        if (i != 0) const Divider(height: 1, indent: 56, endIndent: 16),
        tiles[i],
      ],
    ],
  ),
);

class AppearancePage extends StatefulWidget {
  const AppearancePage({
    super.key,
    required this.save,
    this.preview,
    this.initial,
  });
  final Future<void> Function(Map<String, String>) save;
  final Map<String, String>? initial;
  final Widget Function(Map<String, String>, int, ValueChanged<int>)? preview;
  @override
  State<AppearancePage> createState() => _AppearancePageState();
}

const _base = {
  'density': 'normal',
  'streak': '0',
  'numbers': '1',
  'summary': '1',
  'matrix': '1',
  'shape': 'dot',
  'size': 'normal',
  'compact': '0',
  'startMode': 'last',
  'theme': 'system',
  'amoled': '0',
  'accent': '',
  'motion': '1',
  'haptic': '1',
};
const _styles = {
  'Классика': {
    'density': 'normal',
    'matrix': '1',
    'numbers': '1',
    'size': 'normal',
    'streak': '0',
  },
  'Воздух': {
    'density': 'air',
    'matrix': '1',
    'numbers': '1',
    'size': 'large',
    'streak': '1',
  },
  'Фокус': {
    'density': 'dense',
    'matrix': '0',
    'numbers': '1',
    'size': 'normal',
    'streak': '0',
  },
};

class _AppearancePageState extends State<AppearancePage> {
  late final original = appearance.value;
  Map<String, String>? lastPreview;
  late Map<String, String> draft = {..._base, ...(widget.initial ?? original)};
  int sample = 0;
  bool saved = false, saving = false;
  late final sets = readSets();
  Map<String, Map<String, String>> readSets() {
    try {
      final raw = jsonDecode(draft['sets'] ?? '{}') as Map;
      return {
        for (final e in raw.entries)
          e.key as String: Map<String, String>.from(e.value as Map),
      };
    } catch (_) {
      return {};
    }
  }

  void revise(Map<String, String> values) {
    setState(() {
      draft = {...draft, ...values};
      if (draft['matrix'] == '0' && draft['numbers'] == '0') {
        draft[values.containsKey('matrix') ? 'numbers' : 'matrix'] = '1';
      }
    });
    appearance.value = lastPreview = {...original, ...draft};
  }

  Future<void> apply(BuildContext ctx, String key, String value) async {
    final recent = {
      if (value.isNotEmpty) value,
      ...(draft['recent'] ?? '').split(','),
    }.where((e) => RegExp(r'^[A-Fa-f0-9]{6}$').hasMatch(e)).take(6);
    revise({key: value, if (key == 'accent') 'recent': recent.join(',')});
  }

  Future<void> commit() async {
    if (saving) return;
    setState(() => saving = true);
    try {
      final values = {
        for (final key in [..._base.keys, 'recent']) key: draft[key] ?? '',
        'sets': jsonEncode(sets),
      };
      await widget.save(values);
      if (!mounted) return;
      saved = true;
      appearance.value = {...original, ...values};
      unawaited(refreshWidgets());
      Navigator.maybePop(context);
    } catch (_) {
      if (!mounted) return;
      setState(() => saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Не удалось сохранить. Попробуй ещё раз.'),
        ),
      );
    }
  }

  @override
  void dispose() {
    if (!saved) {
      final pending = lastPreview;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (identical(appearance.value, pending)) appearance.value = original;
      });
    }
    super.dispose();
  }

  Future<void> nameSet([String? old]) async {
    var name = old ?? '';
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(old == null ? 'Сохранить набор' : 'Переименовать'),
        content: TextFormField(
          initialValue: name,
          maxLength: 32,
          autofocus: true,
          onChanged: (s) => name = s.trim(),
          decoration: const InputDecoration(labelText: 'Название'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, name),
            child: const Text('Готово'),
          ),
        ],
      ),
    );
    if (result == null || result.isEmpty || !mounted || result == old) return;
    if (sets.containsKey(result)) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Такой набор уже есть')));
      return;
    }
    setState(
      () => sets[result] = old == null
          ? {for (final k in _base.keys) k: draft[k]!}
          : sets.remove(old)!,
    );
  }

  Widget choice(String title, String key, Map<String, String> options) =>
      ListTile(
        title: Text(title),
        subtitle: Text(options[draft[key]] ?? options.values.first),
        trailing: const Icon(Icons.unfold_more),
        onTap: () async {
          final next = await _choose(context, title, options, draft[key]);
          if (next != null && mounted) revise({key: next});
        },
      );
  @override
  Widget build(BuildContext context) {
    final prefs = draft;
    final ctx = context;
    final colors = Theme.of(ctx).colorScheme;
    final mode = prefs['theme'] ?? 'system';
    final accent = prefs['accent'] ?? '';
    const defaultAccent = '007AFF';
    const swatches = [
      '008577',
      defaultAccent,
      '6355D8',
      'AB47BC',
      'E34A78',
      'EA5825',
      'C79A12',
      '409653',
    ];
    Widget heading(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(6, 4, 0, 10),
      child: Text(
        text,
        style: Theme.of(ctx).textTheme.titleMedium
            ?.copyWith(fontWeight: FontWeight.w600),
      ),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Оформление')),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Wrap(
            alignment: WrapAlignment.spaceEvenly,
            children: [
              TextButton(
                onPressed: saving ? null : () => Navigator.maybePop(context),
                child: const Text('Отменить'),
              ),
              FilledButton(
                onPressed: saving ? null : commit,
                child: const Text('Применить'),
              ),
            ],
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (widget.preview != null &&
                MediaQuery.sizeOf(context).height > 800 &&
                MediaQuery.textScalerOf(context).scale(16) <= 18 &&
                MediaQuery.viewInsetsOf(context).bottom == 0)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: widget.preview!(
                  prefs,
                  sample,
                  (i) => setState(() => sample = i),
                ),
              ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (widget.preview != null &&
                      (MediaQuery.sizeOf(context).height <= 800 ||
                          MediaQuery.textScalerOf(context).scale(16) > 18 ||
                          MediaQuery.viewInsetsOf(context).bottom != 0))
                    widget.preview!(
                      prefs,
                      sample,
                      (i) => setState(() => sample = i),
                    ),
                  heading('Готовые стили'),
                  Wrap(
                    alignment: WrapAlignment.spaceAround,
                    spacing: 4,
                    children: [
                      for (final e in _styles.entries)
                        TextButton(
                          onPressed: () => revise(e.value),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 66,
                                height: 44,
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: colors.surfaceContainerHigh,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Column(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceEvenly,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.circle_outlined,
                                          size: e.key == 'Воздух' ? 18 : 12,
                                        ),
                                        const SizedBox(width: 4),
                                        Expanded(
                                          child: LinearProgressIndicator(
                                            value: .65,
                                            color: colors.primary,
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (e.key != 'Фокус')
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          for (int j = 0; j < 7; j++)
                                            Icon(
                                              Icons.circle,
                                              size: e.key == 'Воздух' ? 7 : 5,
                                              color: j % 3 == 0
                                                  ? colors.outlineVariant
                                                  : colors.primary,
                                            ),
                                        ],
                                      ),
                                  ],
                                ),
                              ),
                              Text(e.key),
                            ],
                          ),
                        ),
                    ],
                  ),
                  ListTile(
                    title: const Text('Движение'),
                    trailing: Text(_intensities[_intensity]),
                    onTap: () async {
                      final v = await showModalBottomSheet<int>(
                        context: ctx,
                        builder: (_) => _MotionPicker(_intensity),
                      );
                      if (v != null && ctx.mounted) {
                        await apply(ctx, 'motion', '$v');
                      }
                    },
                  ),
                  SwitchListTile(
                    title: const Text('Тактильный отклик'),
                    value: prefs['haptic'] != '0',
                    onChanged: (v) => apply(ctx, 'haptic', v ? '1' : '0'),
                  ),
                  heading('Режим'),
                  Card(
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(10),
                          child: Wrap(
                            spacing: 6,
                            children: [
                              for (final m in ThemeMode.values)
                                ChoiceChip(
                                  showCheckmark: false,
                                  label: Text(
                                    ['Система', 'Светлая', 'Тёмная'][m.index],
                                  ),
                                  selected: mode == m.name,
                                  onSelected: (_) =>
                                      apply(ctx, 'theme', m.name),
                                ),
                            ],
                          ),
                        ),
                        const Divider(height: 1),
                        const Padding(
                          padding: EdgeInsets.only(top: 12),
                          child: Text('Палитра тёмной темы'),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(8, 4, 8, 12),
                          child: Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 6,
                            children: [
                              for (final black in [false, true])
                                ChoiceChip(
                                  showCheckmark: false,
                                  avatar: Container(
                                    width: 18,
                                    height: 18,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: black
                                          ? Colors.black
                                          : const Color(0xff1c1c20),
                                      border: Border.all(color: colors.outline),
                                    ),
                                  ),
                                  label: Text(
                                    black ? 'AMOLED' : 'По умолчанию',
                                  ),
                                  selected: (prefs['amoled'] == '1') == black,
                                  onSelected: (_) =>
                                      apply(ctx, 'amoled', black ? '1' : '0'),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  heading('Акцентный цвет'),
                  Card(
                    child: Column(
                      children: [
                        Wrap(
                          alignment: WrapAlignment.center,
                          children: [
                            for (final hex in {
                              ...swatches,
                              ...(prefs["recent"] ?? "")
                                  .split(",")
                                  .where(
                                    (s) =>
                                        RegExp(r"^[A-Fa-f0-9]{6}$").hasMatch(s),
                                  ),
                            })
                              IconButton(
                                tooltip: '#$hex',
                                onPressed: () => apply(
                                  ctx,
                                  'accent',
                                  hex == defaultAccent ? '' : hex,
                                ),
                                icon: CircleAvatar(
                                  radius: 17,
                                  backgroundColor: Color(
                                    0xff000000 | int.parse(hex, radix: 16),
                                  ),
                                  child:
                                      (accent.isEmpty
                                              ? defaultAccent
                                              : accent) ==
                                          hex
                                      ? Icon(
                                          Icons.check,
                                          color:
                                              Color(
                                                    0xff000000 |
                                                        int.parse(
                                                          hex,
                                                          radix: 16,
                                                        ),
                                                  ).computeLuminance() >
                                                  .179
                                              ? Colors.black
                                              : Colors.white,
                                        )
                                      : null,
                                ),
                              ),
                          ],
                        ),
                        ListTile(
                          leading: Icon(Icons.colorize, color: colors.primary),
                          title: const Text('Свой цвет'),
                          subtitle: accent.isEmpty ? null : Text('#$accent'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () async {
                            final result = await showDialog<String>(
                              context: ctx,
                              builder: (_) => _ColorPicker(
                                initial: accent.isEmpty
                                    ? colors.primary.toARGB32() & 0xffffff
                                    : int.parse(accent, radix: 16),
                              ),
                            );
                            if (result != null && ctx.mounted) {
                              await apply(ctx, 'accent', result);
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                  const Text(
                    'Цвета привычек сохраняются. Оттенки интерфейса подстраиваются под контраст темы.',
                  ),
                  heading('Главный экран'),
                  _section([
                    choice('При запуске', 'startMode', {
                      'last': 'Последний режим',
                      '0': 'Карточки',
                      '1': 'Последние 5 дней',
                      '2': 'За месяц',
                    }),
                    choice('Привычек в ряду', 'compact', {
                      '0': 'Одна',
                      '1': 'Две',
                    }),
                    choice('Плотность', 'density', {
                      'normal': 'Обычная',
                      'air': 'Свободная',
                      'dense': 'Компактная',
                    }),
                    for (final e in {
                      'streak': 'Серия',
                      'numbers': 'Численный прогресс',
                      'matrix': 'Матрица',
                      'summary': 'Итог дня',
                    }.entries)
                      SwitchListTile(
                        title: Text(e.value),
                        value: prefs[e.key] == '1',
                        onChanged: (v) => revise({e.key: v ? '1' : '0'}),
                      ),
                    choice('Форма', 'shape', {
                      'dot': 'Точки',
                      'square': 'Скруглённые квадраты',
                    }),
                    choice('Размер', 'size', {
                      'normal': 'Обычный',
                      'large': 'Крупный',
                    }),
                  ]),
                  heading('Мои наборы'),
                  _section([
                    for (final name in sets.keys)
                      ListTile(
                        title: Text(name),
                        onTap: () => revise(sets[name]!),
                        trailing: PopupMenuButton<String>(
                          onSelected: (v) {
                            if (v == 'rename') {
                              nameSet(name);
                            } else {
                              setState(() => sets.remove(name));
                            }
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(
                              value: 'rename',
                              child: Text('Переименовать'),
                            ),
                            PopupMenuItem(
                              value: 'delete',
                              child: Text('Удалить'),
                            ),
                          ],
                        ),
                      ),
                    ListTile(
                      title: const Text('Сохранить набор'),
                      leading: const Icon(Icons.add),
                      onTap: () => nameSet(),
                    ),
                  ]),
                  TextButton(
                    onPressed: () => revise(_base),
                    child: const Text('Сбросить раздел'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ColorPicker extends StatefulWidget {
  const _ColorPicker({required this.initial});
  final int initial;
  @override
  State<_ColorPicker> createState() => _ColorPickerState();
}

class _ColorPickerState extends State<_ColorPicker> {
  late int rgb = widget.initial;
  String get hex => rgb.toRadixString(16).padLeft(6, '0').toUpperCase();
  late final field = TextEditingController(text: hex);
  bool valid = true;
  @override
  void dispose() {
    field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('Свой цвет'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          height: 52,
          decoration: BoxDecoration(
            color: Color(0xff000000 | rgb),
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: field,
          decoration: InputDecoration(
            labelText: 'HEX',
            prefixText: '#',
            errorText: valid ? null : 'Введите 6 символов',
          ),
          onChanged: (v) => setState(() {
            final value = v.trim().replaceFirst(RegExp(r'^#'), '');
            valid = RegExp(r'^[a-fA-F0-9]{6}$').hasMatch(value);
            if (valid) rgb = int.parse(value, radix: 16);
          }),
        ),
        for (int i = 0; i < 3; i++)
          Row(
            children: [
              Text('RGB'[i]),
              Expanded(
                child: Slider(
                  min: 0,
                  max: 255,
                  divisions: 255,
                  value: ((rgb >> (16 - i * 8)) & 255).toDouble(),
                  onChanged: (v) => setState(() {
                    final shift = 16 - i * 8;
                    rgb = (rgb & ~(255 << shift)) | (v.round() << shift);
                    field.text = hex;
                    valid = true;
                  }),
                ),
              ),
            ],
          ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Отмена'),
      ),
      FilledButton(
        onPressed: valid ? () => Navigator.pop(context, hex) : null,
        child: const Text('Применить'),
      ),
    ],
  );
}
