part of 'today.dart';

const _blocks = {
  'level': 'Уровень',
  'focus': 'Фокус недели',
  'awards': 'Награды',
  'stats': 'Статистика',
  'favorite': 'Любимая привычка',
};
const _metrics = {
  'days': 'Активные дни · 7 дней',
  'week': 'Цели с понедельника',
  'marks': 'Отметки · 30 дней',
  'total': 'Все достигнутые цели',
};

class LocalProfile {
  static const key = 'profile.v1';
  String name = '',
      bio = '',
      focus = '',
      icon = '',
      cover = 'dots',
      photo = '',
      wall = '',
      badge = '';
  int? week, color, favorite;
  List<String> order = _blocks.keys.toList(),
      hidden = [],
      pins = [],
      stats = ['days', 'week', 'marks'];
  LocalProfile();
  static String trim(String s, int max) =>
      s.trim().characters.take(max).join().trim();
  static LocalProfile read(String? raw) {
    final p = LocalProfile();
    if (raw == null) return p;
    try {
      final d = jsonDecode(raw) as Map;
      if (d['v'] != 1) return p;
      String text(String k, int count) =>
          trim(d[k] is String ? d[k] : '', count);
      String file(String k) =>
          RegExp(r'^[a-f0-9]{32}\.png$').hasMatch(text(k, 36))
          ? text(k, 36)
          : '';
      List<String> list(
        String k,
        Iterable<String> allowed,
        List<String> fallback,
      ) => d[k] is List
          ? (d[k] as List)
                .whereType<String>()
                .where(allowed.contains)
                .toSet()
                .toList()
          : fallback;
      p.name = text('name', 32);
      p.bio = text('bio', 100);
      p.focus = text('focus', 80);
      p.icon = text('icon', 16);
      p.photo = file('photo');
      p.wall = file('wall');
      p.cover =
          const [
            'none',
            'dots',
            'solid',
            'gradient',
            'image',
          ].contains(d['cover'])
          ? d['cover']
          : 'dots';
      p.favorite = d['favorite'] is int ? d['favorite'] : null;
      p.week = d['week'] is int && (d['week'] as int).abs() < 1000000
          ? d['week']
          : null;
      p.color = d['color'] is int ? d['color'] : null;
      p.order = {...list('order', _blocks.keys, []), ..._blocks.keys}.toList();
      p.hidden = list('hidden', _blocks.keys, []);
      p.stats = list('stats', _metrics.keys, p.stats).take(3).toList();
      final titles = Progression([], nowDay).medals.map((m) => m.title);
      p.pins = list('pins', titles, []).take(3).toList();
      p.badge = text('badge', 48);
      return p;
    } catch (_) {
      return LocalProfile();
    }
  }

  String encode() => jsonEncode({
    'v': 1,
    'name': trim(name, 32),
    'bio': trim(bio, 100),
    'focus': trim(focus, 80),
    'week': week,
    'icon': icon,
    'photo': photo,
    'wall': wall,
    'badge': badge,
    'cover': cover,
    'color': color,
    'favorite': favorite,
    'order': order,
    'hidden': hidden,
    'stats': stats,
    'pins': pins,
  });
  String get initials => trim(name, 32)
      .split(RegExp(r'\s+'))
      .where((x) => x.isNotEmpty)
      .take(2)
      .map((w) => w.characters.first)
      .join()
      .toUpperCase();
  Color tint(BuildContext context) =>
      color == null ? Theme.of(context).colorScheme.primary : Color(color!);
  List<Medal> earned(Progression progress) => [
    for (final title in pins)
      ...progress.medals.where((m) => m.title == title && m.won),
  ];
}

extension _Personal on _TodayState {
  LocalProfile get person => LocalProfile.read(prefs[LocalProfile.key]);
  File media(String name) => File('${db.db.path}.images/$name');
  Future<void> saveProfile(
    LocalProfile profile,
    Map<String, Uint8List> images,
  ) async {
    final original = person;
    final next = LocalProfile.read(profile.encode());
    final added = <File>[];
    final session = widget.session['db'];
    try {
      for (final e in images.entries) {
        final name = '${uid()}.png';
        final file = media(name);
        await file.parent.create(recursive: true);
        added.add(file);
        await file.writeAsBytes(e.value, flush: true);
        if (e.key == 'photo') {
          next.photo = name;
        } else {
          next.wall = name;
        }
      }
      if (!mounted || session != widget.session['db']) {
        throw StateError('Сессия изменена');
      }
      await pref(LocalProfile.key, next.encode());
    } catch (_) {
      for (final file in added) {
        if (await file.exists()) await file.delete();
      }
      rethrow;
    }
    for (final path in [original.photo, original.wall]) {
      if (path.isEmpty || path == next.photo || path == next.wall) continue;
      try {
        final file = media(path);
        await FileImage(file).evict();
        if (await file.exists()) await file.delete();
      } on FileSystemException {
        debugPrint('Фото недоступно');
      }
    }
  }

  Widget picture(String path, Uint8List? bytes, Widget fallback) {
    if (bytes == null && path.isEmpty) return fallback;
    try {
      final ImageProvider image = bytes == null
          ? FileImage(media(path))
          : MemoryImage(bytes);
      return Image(
        image: image,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (_, _, _) => fallback,
      );
    } catch (_) {
      return fallback;
    }
  }

  Widget avatar(
    BuildContext ctx,
    LocalProfile p,
    double size, [
    Uint8List? draft,
  ]) {
    final color = p.tint(ctx);
    final ink = contrastInk(color);
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Theme.of(ctx).colorScheme.surfaceContainer,
      ),
      child: ClipOval(
        child: ColoredBox(
          color: color,
          child: picture(
            p.photo,
            draft,
            Center(
              child: p.icon.isNotEmpty
                  ? habitGlyph(p.icon, ink, size * .52)
                  : p.initials.isEmpty
                  ? Icon(Icons.person_outline, color: ink, size: size * .54)
                  : FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        p.initials,
                        style: TextStyle(
                          color: ink,
                          fontSize: size * .34,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget profileRow() {
    final p = person;
    return Card(
      child: ListTile(
        leading: avatar(context, p, 48),
        title: Text(p.name.isEmpty ? 'Мой профиль' : p.name),
        subtitle: Text(
          p.name.isEmpty
              ? 'Добавить имя и фото'
              : 'Уровень ${progress.level} · ${progress.xp} XP',
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => _ProfilePage(this)),
        ),
      ),
    );
  }

  Widget profileHeader(
    BuildContext ctx,
    LocalProfile p, [
    Map<String, Uint8List> images = const {},
  ]) {
    final color = p.tint(ctx);
    final cover = p.cover != 'none';
    final badge = p
        .earned(progress)
        .where((m) => m.title == p.badge)
        .firstOrNull;
    final surface = Theme.of(ctx).colorScheme.surfaceContainer;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: cover ? 188 : 104,
            child: Stack(
              alignment: Alignment.topCenter,
              children: [
                if (cover)
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    height: 144,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: color,
                        gradient: p.cover == 'gradient'
                            ? LinearGradient(
                                colors: [
                                  color,
                                  Color.lerp(surface, color, .18)!,
                                ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              )
                            : null,
                      ),
                      child: p.cover == 'dots'
                          ? CustomPaint(painter: _CoverDots(contrastInk(color)))
                          : p.cover == 'image'
                          ? picture(p.wall, images['wall'], const SizedBox())
                          : null,
                    ),
                  ),
                Positioned(
                  bottom: 0,
                  child: avatar(ctx, p, 88, images['photo']),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Column(
              children: [
                Text(
                  p.name.trim().isEmpty ? 'Мой профиль' : p.name.trim(),
                  textAlign: TextAlign.center,
                  style: Theme.of(ctx).textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                if (p.bio.trim().isNotEmpty)
                  Text(p.bio.trim(), textAlign: TextAlign.center),
                if (badge != null)
                  ActionChip(
                    avatar: Icon(badge.icon),
                    label: Text(badge.title),
                    onPressed: () => medalInfo(ctx, badge),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

void medalInfo(BuildContext ctx, Medal medal) => showDialog<void>(
  context: ctx,
  builder: (c) => AlertDialog(
    scrollable: true,
    title: Text(medal.title),
    content: Text(
      '${medal.description}\n${medal.value} из ${medal.goal} · +${medal.bonus} XP',
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(c),
        child: const Text('Готово'),
      ),
    ],
  ),
);

class _CoverDots extends CustomPainter {
  const _CoverDots(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (double x = 10; x < size.width; x += 16) {
      for (double y = 10; y < size.height; y += 16) {
        paint.color = color.withValues(
          alpha: .11 + .13 * (1 + math.sin(x / 35 + y / 23)),
        );
        canvas.drawCircle(Offset(x, y), 4, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_CoverDots old) => color != old.color;
}

class _ProfilePage extends StatefulWidget {
  const _ProfilePage(this.app);
  final _TodayState app;
  @override
  State<_ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<_ProfilePage> {
  _TodayState get app => widget.app;
  Future<void> edit() async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => _ProfileEditor(app)),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
    valueListenable: app.revision,
    builder: (_, _, _) {
      final p = app.person;
      final h = app.active.where((h) => h.id == p.favorite).firstOrNull;
      final progress = app.progress;
      final today = app.today, week = boundary(today, 1);
      final days = <int>{};
      int marks = 0, goals = 0;
      for (final habit in app.active) {
        final met = <int>{};
        for (final e in habit.history.entries) {
          if (e.key > today || e.value <= 0) continue;
          if (e.key >= today - 6) days.add(e.key);
          if (e.key >= today - 29) marks += e.value;
          if (e.key >= week && habit.count(e.key) >= habit.rule(e.key).goal) {
            met.add(habit.first(e.key));
          }
        }
        goals += met.length;
      }
      final metrics = {
        'days': days.length,
        'week': goals,
        'marks': marks,
        'total': progress.completed,
      };
      final pins = p.earned(progress);
      Widget block(String k) => switch (k) {
        'level' => Card(
          child: ListTile(
            leading: const Icon(Icons.bolt),
            title: Text('Уровень ${progress.level} · ${progress.xp} XP'),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 8),
                LinearProgressIndicator(value: progress.fraction),
                Text('До следующего уровня · ${progress.remaining} XP'),
              ],
            ),
            onTap: () {
              Navigator.pop(context);
              app.paint(() => app.tab = 1);
            },
          ),
        ),
        'focus' => Card(
          child: Column(
            children: [
              ListTile(
                title: Text(
                  p.week == null
                      ? 'Фокус недели'
                      : 'Фокус · с ${label(p.week!)}',
                ),
                subtitle: Text(
                  p.focus.isEmpty ? 'Добавить фокус недели' : p.focus,
                ),
                onTap: edit,
              ),
              if (p.focus.isNotEmpty && p.week != week)
                Wrap(
                  children: [
                    TextButton(
                      onPressed: () async {
                        p.week = week;
                        try {
                          await app.saveProfile(p, {});
                          if (mounted) setState(() {});
                        } catch (_) {
                          app.toast('Не удалось перенести фокус');
                        }
                      },
                      child: const Text('Перенести на эту неделю'),
                    ),
                    TextButton(onPressed: edit, child: const Text('Заменить')),
                  ],
                ),
            ],
          ),
        ),
        'favorite' => Card(
          child: ListTile(
            title: const Text('Любимая привычка'),
            subtitle: Text(
              h == null
                  ? 'Выбрать привычку'
                  : '${h.name} · ${h.count(today)} из ${h.goal}',
            ),
            onTap: h == null
                ? edit
                : () {
                    Navigator.pop(context);
                    app.paint(() => app.tab = 0);
                    app.openHabit(h);
                  },
          ),
        ),
        'awards' => _section([
          ListTile(
            title: Text('Награды · ${progress.unlocked}'),
            subtitle: pins.isEmpty ? const Text('Открыть достижения') : null,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => RewardPage(progress)),
            ),
          ),
          for (final medal in pins)
            ListTile(
              leading: Icon(medal.icon),
              title: Text(medal.title),
              onTap: () => medalInfo(context, medal),
            ),
        ]),
        _ => _section([
          const ListTile(title: Text('Статистика')),
          for (final key in p.stats)
            ListTile(
              title: Text(_metrics[key]!),
              trailing: Text('${metrics[key]}'),
            ),
        ]),
      };
      return Scaffold(
        appBar: AppBar(
          title: const Text('Профиль'),
          actions: [TextButton(onPressed: edit, child: const Text('Изменить'))],
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              app.profileHeader(context, p),
              if (app.active.isEmpty)
                FilledButton(
                  onPressed: () {
                    Navigator.pop(context);
                    app.paint(() => app.tab = 0);
                    app.add();
                  },
                  child: const Text('Создать первую привычку'),
                ),
              for (final k in p.order)
                if (!p.hidden.contains(k)) block(k),
              Card(
                child: ListTile(
                  title: const Text('Аккаунт'),
                  subtitle: Text(
                    app.widget.session['name'] == null
                        ? 'Войти или создать аккаунт'
                        : 'Управление и выход',
                  ),
                  leading: const Icon(Icons.manage_accounts_outlined),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          AccountPage(app.widget.session, app.widget.reload),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _ProfileEditor extends StatefulWidget {
  const _ProfileEditor(this.app);
  final _TodayState app;
  @override
  State<_ProfileEditor> createState() => _ProfileEditorState();
}

class _ProfileEditorState extends State<_ProfileEditor> {
  _TodayState get app => widget.app;
  late final LocalProfile p = app.person;
  late final String start = app.person.encode();
  final images = <String, Uint8List>{};
  bool busy = false, leaving = false;
  String? error;
  bool get dirty => images.isNotEmpty || p.encode() != start;
  Future<void> leave({bool ask = true}) async {
    if (busy || leaving) return;
    if (ask &&
        dirty &&
        !await confirm(
          context,
          'Отказаться от изменений?',
          'Черновик не сохранится.',
          yes: 'Отказаться',
        )) {
      return;
    }
    if (!mounted) return;
    setState(() => leaving = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.pop(context);
    });
  }

  Future<void> save() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await app.saveProfile(p, images);
      if (!mounted) return;
      busy = false;
      await leave(ask: false);
    } catch (_) {
      if (mounted) {
        setState(() {
          busy = false;
          error = 'Не удалось сохранить. Попробуй ещё раз.';
        });
      }
    }
  }

  Future<void> photo(bool avatar) async {
    final profile = app.widget.session['db'];
    try {
      final source = await widgets.invokeMethod<Uint8List>('profilePhoto');
      if (!mounted ||
          !app.mounted ||
          profile != app.widget.session['db'] ||
          source == null) {
        return;
      }
      final cropped = await Navigator.push<Uint8List>(
        context,
        MaterialPageRoute(builder: (_) => _Crop(source, avatar)),
      );
      if (!mounted ||
          !app.mounted ||
          profile != app.widget.session['db'] ||
          cropped == null) {
        return;
      }
      setState(() {
        images[avatar ? 'photo' : 'wall'] = cropped;
        if (avatar) {
          p.icon = '';
        } else {
          p.cover = 'image';
        }
      });
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Не удалось открыть фото. Выбери другое.');
      }
    }
  }

  Widget field(
    String label,
    String initial,
    int max,
    ValueChanged<String> changed,
  ) => Padding(
    padding: const EdgeInsets.all(8),
    child: TextFormField(
      initialValue: initial,
      decoration: InputDecoration(labelText: label),
      maxLines: null,
      maxLength: max,
      onChanged: (s) => setState(() => changed(s)),
    ),
  );
  void move(List<String> list, int from, int to) =>
      setState(() => list.insert(to, list.removeAt(from)));
  Widget arrows(List<String> list, int index) => Wrap(
    children: [
      IconButton(
        tooltip: 'Выше',
        onPressed: index == 0 ? null : () => move(list, index, index - 1),
        icon: const Icon(Icons.arrow_upward),
      ),
      IconButton(
        tooltip: 'Ниже',
        onPressed: index + 1 == list.length
            ? null
            : () => move(list, index, index + 1),
        icon: const Icon(Icons.arrow_downward),
      ),
    ],
  );
  @override
  Widget build(BuildContext context) {
    final earned = app.progress.medals.where((m) => m.won);
    final color = p.tint(context);
    return PopScope(
      canPop: leaving || (!dirty && !busy),
      onPopInvokedWithResult: (popped, _) {
        if (!popped) leave();
      },
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leadingWidth: 120,
          leading: TextButton(
            onPressed: busy ? null : () => leave(ask: false),
            child: const FittedBox(child: Text('Отмена')),
          ),
          actions: [
            TextButton(
              onPressed: busy ? null : save,
              child: const Text('Готово'),
            ),
          ],
        ),
        body: SafeArea(
          child: AbsorbPointer(
            absorbing: busy,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (error != null)
                  Text(
                    error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                app.profileHeader(context, p, images),
                const ListTile(title: Text('О себе')),
                Card(
                  child: Column(
                    children: [
                      field('Имя', p.name, 32, (s) => p.name = s),
                      field('Подпись', p.bio, 100, (s) => p.bio = s),
                      field('Фокус недели', p.focus, 80, (s) {
                        p.focus = s;
                        p.week = s.trim().isEmpty ? null : boundary(nowDay, 1);
                      }),
                    ],
                  ),
                ),
                const ListTile(title: Text('Аватар и обложка')),
                _section([
                  ListTile(
                    title: const Text('Цвет профиля'),
                    leading: CircleAvatar(backgroundColor: color),
                    onTap: () async {
                      final rgb = await showDialog<int>(
                        context: context,
                        builder: (ctx) => SimpleDialog(
                          title: const Text('Цвет профиля'),
                          children: [
                            Wrap(
                              children: [
                                for (final e in palette.entries)
                                  IconButton(
                                    tooltip: e.value,
                                    icon: CircleAvatar(
                                      backgroundColor: Color(e.key),
                                    ),
                                    onPressed: () => Navigator.pop(ctx, e.key),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      );
                      if (mounted && rgb != null) setState(() => p.color = rgb);
                    },
                  ),
                  ListTile(
                    title: const Text('Подобрать под тему'),
                    onTap: () => setState(() => p.color = null),
                  ),
                  ListTile(
                    title: const Text('Выбрать символ'),
                    leading: const Icon(Icons.emoji_emotions_outlined),
                    onTap: () async {
                      final selected = await Navigator.push<String>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => IconLibrary(
                            p.icon.isEmpty ? symbols.first : p.icon,
                            color,
                          ),
                        ),
                      );
                      if (selected != null && mounted) {
                        setState(() {
                          p.icon = selected;
                          p.photo = '';
                          images.remove('photo');
                        });
                      }
                    },
                  ),
                  ListTile(
                    title: Text(
                      p.photo.isNotEmpty || images.containsKey('photo')
                          ? 'Заменить фото'
                          : 'Выбрать фото',
                    ),
                    onTap: () => photo(true),
                  ),
                  if (p.icon.isNotEmpty ||
                      p.photo.isNotEmpty ||
                      images.containsKey('photo'))
                    ListTile(
                      title: const Text('Убрать аватар · инициалы'),
                      onTap: () => setState(() {
                        p.icon = '';
                        p.photo = '';
                        images.remove('photo');
                      }),
                    ),
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Wrap(
                      spacing: 6,
                      children: [
                        for (final e in {
                          'none': 'Без обложки',
                          'solid': 'Цвет',
                          'gradient': 'Градиент',
                          'dots': 'Точки',
                          if (p.wall.isNotEmpty || images.containsKey('wall'))
                            'image': 'Фото',
                        }.entries)
                          ChoiceChip(
                            label: Text(e.value),
                            selected: p.cover == e.key,
                            onSelected: (_) => setState(() => p.cover = e.key),
                          ),
                      ],
                    ),
                  ),
                  ListTile(
                    title: const Text('Фото для обложки'),
                    onTap: () => photo(false),
                  ),
                  if (p.wall.isNotEmpty || images.containsKey('wall'))
                    ListTile(
                      title: const Text('Удалить фото обложки'),
                      onTap: () => setState(() {
                        p.cover = 'none';
                        p.wall = '';
                        images.remove('wall');
                      }),
                    ),
                ]),
                const ListTile(title: Text('Что показывать')),
                Card(
                  child: ReorderableListView.builder(
                    physics: const NeverScrollableScrollPhysics(),
                    shrinkWrap: true,
                    buildDefaultDragHandles: false,
                    itemCount: p.order.length,
                    onReorderItem: (a, b) => move(p.order, a, b),
                    itemBuilder: (_, i) {
                      final k = p.order[i];
                      return Column(
                        key: ValueKey(k),
                        children: [
                          SwitchListTile(
                            secondary: ReorderableDragStartListener(
                              index: i,
                              child: const Icon(Icons.drag_handle),
                            ),
                            title: Text(_blocks[k]!),
                            value: !p.hidden.contains(k),
                            onChanged: (v) => setState(() {
                              if (v) {
                                p.hidden.remove(k);
                              } else {
                                p.hidden.add(k);
                              }
                            }),
                          ),
                          arrows(p.order, i),
                        ],
                      );
                    },
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() {
                    p.order = _blocks.keys.toList();
                    p.hidden.clear();
                  }),
                  child: const Text('Восстановить порядок'),
                ),
                _section([
                  ListTile(
                    title: const Text('Любимая привычка'),
                    subtitle: Text(
                      app.active
                              .where((h) => h.id == p.favorite)
                              .firstOrNull
                              ?.name ??
                          'Не выбрана',
                    ),
                    onTap: () async {
                      final result = await _choose(
                        context,
                        'Любимая привычка',
                        {
                          '': 'Не выбрана',
                          for (final h in app.active) '${h.id}': h.name,
                        },
                        p.favorite?.toString(),
                      );
                      if (mounted && result != null) {
                        setState(() => p.favorite = int.tryParse(result));
                      }
                    },
                  ),
                  const ListTile(
                    title: Text('Статистика · до трёх показателей'),
                  ),
                  for (final e in _metrics.entries)
                    CheckboxListTile(
                      title: Text(e.value),
                      value: p.stats.contains(e.key),
                      onChanged: !p.stats.contains(e.key) && p.stats.length >= 3
                          ? null
                          : (v) => setState(() {
                              if (v == true) {
                                p.stats.add(e.key);
                              } else {
                                p.stats.remove(e.key);
                              }
                            }),
                    ),
                  const ListTile(
                    title: Text('Награды · до трёх значков'),
                    subtitle: Text('Звезда закрепляет значок в шапке'),
                  ),
                  if (earned.isEmpty)
                    const ListTile(
                      title: Text('Выполни цель, чтобы открыть первую награду'),
                    ),
                  for (final m in earned)
                    CheckboxListTile(
                      title: Text(m.title),
                      value: p.pins.contains(m.title),
                      onChanged: p.pins.length >= 3 && !p.pins.contains(m.title)
                          ? null
                          : (v) => setState(() {
                              if (v == true) {
                                p.pins.add(m.title);
                              } else {
                                p.pins.remove(m.title);
                                if (p.badge == m.title) p.badge = '';
                              }
                            }),
                    ),
                  for (int i = 0; i < p.pins.length; i++)
                    Column(
                      children: [
                        Text(p.pins[i]),
                        Wrap(
                          children: [
                            arrows(p.pins, i),
                            IconButton(
                              tooltip: 'В шапке',
                              onPressed: () => setState(
                                () => p.badge = p.badge == p.pins[i]
                                    ? ''
                                    : p.pins[i],
                              ),
                              icon: Icon(
                                p.badge == p.pins[i]
                                    ? Icons.star
                                    : Icons.star_border,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                ]),
                ListTile(
                  title: const Text('Сбросить оформление'),
                  subtitle: const Text(
                    'Имя, фотографии, журнал и достижения сохранятся.',
                  ),
                  onTap: () => setState(() {
                    p.cover = 'dots';
                    p.color = null;
                    p.icon = '';
                    p.order = _blocks.keys.toList();
                    p.hidden.clear();
                    p.badge = '';
                    p.stats = LocalProfile().stats;
                  }),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Crop extends StatefulWidget {
  const _Crop(this.bytes, this.avatar);
  final Uint8List bytes;
  final bool avatar;
  @override
  State<_Crop> createState() => _CropState();
}

class _CropState extends State<_Crop> {
  final region = GlobalKey();
  final transform = TransformationController();
  late final dimensions = decode();
  bool saving = false;
  Future<double> decode() async {
    final codec = await ui.instantiateImageCodec(widget.bytes);
    final frame = await codec.getNextFrame();
    final ratio = frame.image.width / frame.image.height;
    frame.image.dispose();
    codec.dispose();
    return ratio;
  }

  @override
  void dispose() {
    transform.dispose();
    super.dispose();
  }

  Future<void> finish() async {
    if (saving) return;
    setState(() => saving = true);
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    try {
      final render =
          region.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await render.toImage(
        pixelRatio: (widget.avatar ? 480 : 1080) / render.size.width,
      );
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (mounted) Navigator.pop(context, bytes!.buffer.asUint8List());
    } catch (_) {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Кадрирование')),
    body: SafeArea(
      child: Column(
        children: [
          Expanded(
            child: Center(
              child: FutureBuilder<double>(
                future: dimensions,
                builder: (_, snap) {
                  if (!snap.hasData) {
                    return Text(
                      snap.hasError ? 'Фото недоступно' : 'Подготовка фото…',
                    );
                  }
                  final aspect = widget.avatar ? 1.0 : 2.4;
                  return AspectRatio(
                    aspectRatio: aspect,
                    child: LayoutBuilder(
                      builder: (_, box) {
                        final w = math.max(
                          box.maxWidth,
                          box.maxHeight * snap.data!,
                        );
                        final h = w / snap.data!;
                        final view = RepaintBoundary(
                          key: region,
                          child: ClipRect(
                            child: InteractiveViewer(
                              transformationController: transform,
                              constrained: false,
                              maxScale: 5,
                              child: Image.memory(
                                widget.bytes,
                                width: w,
                                height: h,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                        );
                        return widget.avatar ? ClipOval(child: view) : view;
                      },
                    ),
                  );
                },
              ),
            ),
          ),
          const Text(
            'Перемещай и увеличивай фото',
            textAlign: TextAlign.center,
          ),
          FilledButton(
            onPressed: saving ? null : finish,
            child: const Text('Выбрать'),
          ),
        ],
      ),
    ),
  );
}
