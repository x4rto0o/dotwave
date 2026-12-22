part of 'today.dart';

extension _Transfer on _TodayState {
  Future<void> schedule() => widgets.invokeMethod<void>('alarms', {
    'general': prefs['general'] ?? '',
    'lock': prefs['lock'] ?? '',
  });
  Future<void> lockScreen() async {
    final id = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Прогресс в уведомлении'),
        children: [
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Имя привычки и прогресс могут быть видны без разблокировки. Видимость зависит от настроек Android.',
            ),
          ),
          ListTile(
            title: const Text('Выключить'),
            onTap: () => Navigator.pop(ctx, ''),
          ),
          for (final h in active)
            ListTile(
              title: habitLabel(h),
              onTap: () => Navigator.pop(ctx, h.id.toString()),
            ),
        ],
      ),
    );
    if (id == null) return;
    if (id.isNotEmpty &&
        await widgets.invokeMethod<bool>('permission') != true) {
      toast('Уведомления отключены');
      return;
    }
    await update(() => db.preference('lock', id));
  }

  Future<void> manageWidgets() async {
    Map<String, dynamic> instances = {};
    try {
      instances =
          await widgets.invokeMapMethod<String, dynamic>('widgetIds') ?? {};
    } on MissingPluginException {
      debugPrint('Android widgets unavailable');
    } on PlatformException {
      if (mounted) toast('Не удалось получить список виджетов');
      return;
    }
    if (!mounted) return;
    String widgetTitle(Map info) {
      final names = (info['ids'] as List)
          .map((id) => active.where((h) => h.id == id).firstOrNull?.name)
          .whereType<String>()
          .join(' · ');
      return names.isEmpty ? 'Выбрать привычку' : names;
    }

    final pick = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          children: [
            Text('Виджеты', style: Theme.of(ctx).textTheme.headlineSmall),
            const Text(
              'Размер зависит от лаунчера. Растяни 4×1, чтобы открыть обзор 4×2.',
            ),
            if (instances.isNotEmpty) ...[
              const Divider(),
              Text(
                'На рабочем столе',
                style: Theme.of(ctx).textTheme.titleMedium,
              ),
              for (final entry in instances.entries)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(widgetTitle(entry.value as Map)),
                  subtitle: Text(
                    'Виджет №${instances.keys.toList().indexOf(entry.key) + 1} · ${entry.value["limit"] == 1 ? "2×2" : "4×1"}',
                  ),
                  trailing: const Icon(Icons.tune),
                  onTap: () => Navigator.pop(ctx, int.parse(entry.key)),
                ),
            ],
            const SizedBox(height: 12),
            Text('Добавить виджет', style: Theme.of(ctx).textTheme.titleMedium),
            const SizedBox(height: 8),
            Row(
              children: [
                for (final n in [2, 4])
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: FilledButton.icon(
                        onPressed: () => Navigator.pop(ctx, -n),
                        icon: Icon(
                          n == 2 ? Icons.crop_square : Icons.crop_landscape,
                        ),
                        label: Text(n == 2 ? "2×2" : "4×1"),
                      ),
                    ),
                  ),
              ],
            ),
            for (final i in [0, 1, 2]) ...[
              Text(['Одна цель', 'Быстрая отметка', 'Обзор 4×2'][i]),
              _WidgetPreview(i, active, const {}),
            ],
            const SizedBox(height: 10),
            const Text(
              'После добавления нажми на название в виджете, чтобы выбрать привычки.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
    if (!mounted || pick == null) return;
    if (pick < 0) {
      await pinWidget(-pick);
    } else {
      try {
        final info = instances['$pick'] as Map;
        if (info['style'] == null) {
          await widgets.invokeMethod<void>('configureWidget', pick);
        } else {
          await Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => _WidgetEditor(pick, info, active),
            ),
          );
        }
      } on PlatformException {
        if (mounted) toast('Не удалось открыть настройки виджета');
      }
    }
  }

  Widget settings() => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      profileRow(),
      _section([
        ListTile(
          leading: const Icon(Icons.palette_outlined),
          title: const Text('Оформление'),
          subtitle: const Text('Тема, цвет и AMOLED'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => AppearancePage(
                initial: prefs,
                save: (values) async {
                  await db.savePreferences(values);
                  paint(() => prefs = {...prefs, ...values});
                },
                preview: (options, index, select) {
                  final demo = Habit(
                    -1,
                    'Чтение',
                    3,
                    today - 150,
                    icon: '📚',
                    color: 0xff6844ac,
                  );
                  for (int i = 1; i < 150; i++) {
                    if (i % 4 != 0) demo.history[today - i] = 3;
                  }
                  demo.history[today] = 2;
                  return Column(
                    children: [
                      ExcludeSemantics(
                        child: IgnorePointer(
                          child:
                              options['compact'] == '1' &&
                                  MediaQuery.textScalerOf(context).scale(16) <=
                                      20
                              ? Row(
                                  children: [
                                    Expanded(
                                      child: card(
                                        demo,
                                        today,
                                        sample: options,
                                        small: true,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: card(
                                        Habit(
                                          -2,
                                          'Вода',
                                          1,
                                          today - 20,
                                          icon: '💧',
                                          color: 0xff006982,
                                        ),
                                        today,
                                        sample: options,
                                        small: true,
                                      ),
                                    ),
                                  ],
                                )
                              : card(demo, today, sample: options),
                        ),
                      ),
                      switchViews(sample: index, choose: select),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
        ListTile(
          title: const Text('Привычек в ряду'),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: SegmentedButton<int>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: 1,
                  icon: Icon(Icons.view_agenda_outlined),
                  label: Text('1'),
                ),
                ButtonSegment(
                  value: 2,
                  icon: Icon(Icons.grid_view_rounded),
                  label: Text('2'),
                ),
              ],
              selected: {prefs['compact'] == '1' ? 2 : 1},
              onSelectionChanged: (v) =>
                  pref('compact', v.single == 2 ? '1' : '0'),
            ),
          ),
        ),
        ListTile(
          leading: const Icon(Icons.sort),
          title: const Text('Порядок привычек'),
          onTap: reorder,
        ),
      ]),
      _section([
        ListTile(
          leading: const Icon(Icons.widgets_outlined),
          title: const Text('Виджеты'),
          subtitle: const Text('2×2, 4×1 и обзор 4×2'),
          onTap: manageWidgets,
        ),
      ]),
      _section([
        ListTile(
          leading: const Icon(Icons.notifications_none),
          title: const Text('Общее напоминание'),
          subtitle: Text(alarmLabel(prefs['general'] ?? '')),
          onTap: () => reminder(null),
        ),
        ListTile(
          leading: const Icon(Icons.lock_outline),
          title: const Text('Экран блокировки'),
          subtitle: Text(
            active
                    .where((v) => v.id.toString() == prefs['lock'])
                    .firstOrNull
                    ?.name ??
                'Уведомление с серией и прогрессом',
          ),
          onTap: lockScreen,
        ),
      ]),
      Text(
        'Архив · ${items?.where((h) => h.archived).length ?? 0}',
        style: Theme.of(context).textTheme.titleMedium,
      ),
      for (final h in items ?? <Habit>[])
        if (h.archived)
          ListTile(
            leading: habitGlyph(h.icon, Color(h.color), 24),
            title: Text(h.name),
            subtitle: Text('Отметок · ${h.events.length}'),
            onTap: () => journalArchive(h),
            trailing: Wrap(
              children: [
                IconButton(
                  tooltip: 'Вернуть',
                  icon: const Icon(Icons.unarchive_outlined),
                  onPressed: () => update(() => db.patch(h, {'archived': 0})),
                ),
                IconButton(
                  tooltip: 'Удалить',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => erase(h),
                ),
              ],
            ),
          ),
      const SizedBox(height: 14),
      Text('Данные и перенос', style: Theme.of(context).textTheme.titleMedium),
      _section([
        ListTile(
          leading: const Icon(Icons.save_alt),
          title: const Text('Экспорт JSON'),
          subtitle: const Text('Привычки, архив, цели и заметки'),
          onTap: () => transfer(true),
        ),
        ListTile(
          leading: const Icon(Icons.file_open_outlined),
          title: const Text('Импорт JSON'),
          subtitle: const Text('Проверка и объединение с текущей базой'),
          onTap: () => transfer(false),
        ),
        if ((prefs['link'] ?? '').isEmpty) ...[
          ListTile(
            leading: const Icon(Icons.cloud_upload_outlined),
            title: const Text('Создать общий файл'),
            subtitle: const Text('Выбери папку облачного провайдера Android'),
            onTap: () => connect(true),
          ),
          ListTile(
            leading: const Icon(Icons.link),
            title: const Text('Подключить общий файл Dotwave'),
            onTap: () => connect(false),
          ),
        ] else ...[
          ListTile(
            leading: const Icon(Icons.sync),
            title: const Text('Синхронизировать'),
            subtitle: Text(
              syncing
                  ? 'Идёт обмен…'
                  : prefs['lastSync'] ?? 'При открытии и после изменений',
            ),
            onTap: () => sync(manual: true),
          ),
          ListTile(
            leading: const Icon(Icons.link_off),
            title: const Text('Отключить файл'),
            onTap: syncing
                ? null
                : () async {
                    syncTimer?.cancel();
                    await pref('link', '');
                    await pref('lastSync', '');
                  },
          ),
        ],
      ]),
      const Text(
        'Файл содержит личные заметки в открытом виде. Для синхронизации выбирай свой закрытый файл. Не редактируй его одновременно на разных устройствах.',
      ),
    ],
  );
  Future<void> journalArchive(Habit h) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(h.name),
        children: [
          for (final e in h.events)
            ListTile(
              title: Text(full(e['day'] as int)),
              subtitle: Text(e['note'] as String),
            ),
        ],
      ),
    );
  }

  Future<bool> preview(Snapshot data) => confirm(
    context,
    'Объединить данные?',
    'Привычки с архивом · ${data.habits.where((r) => r["removed"] == 0).length}\nОтметки · ${data.events.where((r) => r["removed"] == 0).length}\nБолее свежие изменения заменят старые, в том числе удаления. Локальные записи с другими идентификаторами сохранятся.',
    yes: 'Объединить',
  );
  Future<void> transfer(bool save) async {
    try {
      if (save) {
        final status = await widgets.invokeMethod<String>(
          'export',
          await db.backup(),
        );
        if (status == 'ok') toast('Копия сохранена');
      } else {
        final raw = await widgets.invokeMethod<String>('import');
        if (raw == null || !mounted) return;
        final data = Snapshot.parse(raw);
        if (await preview(data)) {
          await update(() => db.merge(data));
        }
      }
    } catch (e) {
      toast('Проверь доступ к файлу и формат резервной копии');
    }
  }

  Future<void> connect(bool create) async {
    if (!await confirm(
      context,
      'Общий JSON-файл',
      'Приложение будет читать и обновлять выбранный файл при запуске и после изменений. В него попадут все привычки и заметки. Файл не зашифрован. Выбери личное хранилище с поддержкой записи.',
    )) {
      return;
    }
    try {
      final uri = await widgets.invokeMethod<String>(
        create ? 'create' : 'link',
      );
      if (uri == null) return;
      if (!create) {
        final data = Snapshot.parse(
          (await widgets.invokeMethod<String>('file', {'uri': uri}))!,
        );
        if (!mounted || !await preview(data)) return;
        await db.merge(data);
      } else {
        await widgets.invokeMethod('file', {
          'uri': uri,
          'write': await db.backup(),
        });
      }
      await pref('link', uri);
      await sync(manual: true);
    } catch (e) {
      toast('Не удалось подключить файл. Выбери доступный JSON Dotwave');
    }
  }

  void queueSync() {
    if ((prefs['link'] ?? '').isEmpty) return;
    syncTimer?.cancel();
    syncTimer = Timer(const Duration(seconds: 2), () => sync());
  }

  Future<void> sync({bool manual = false}) async {
    final uri = prefs['link'] ?? '';
    if (uri.isEmpty || !mounted) return;
    if (syncing || busy) {
      queueSync();
      return;
    }
    paint(() => syncing = true);
    try {
      final text = (await widgets.invokeMethod<String>('file', {'uri': uri}))!;
      final data = Snapshot.parse(text);
      await db.merge(data);
      final local = await db.backup();
      if (text != local) {
        final check = await widgets.invokeMethod<String>('file', {'uri': uri});
        if (check != text) {
          queueSync();
          return;
        }
        await widgets.invokeMethod('file', {'uri': uri, 'write': local});
      }
      await pref(
        'lastSync',
        'Обновлено · ${DateTime.now().toString().substring(0, 16)}',
      );
      await update();
      await schedule();
      if (manual) toast('Синхронизировано');
    } catch (e) {
      toast('Обмен недоступен. Данные на телефоне сохранены');
    } finally {
      paint(() => syncing = false);
    }
  }
}
