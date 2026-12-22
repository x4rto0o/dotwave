import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/physics.dart';
import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoPage, CupertinoPageRoute, showCupertinoSheet;

import 'package:material_ui/material_ui.dart';

import 'store.dart';

import 'dart:ui' as ui;
import 'dart:math' as math;

import 'dart:io' show Platform, File, FileSystemException;

import 'package:flutter/rendering.dart'
    show RenderRepaintBoundary, SemanticsProperties;
part 'profile.dart';
part 'actions.dart';
part 'motion.dart';
part 'rewards.dart';
part 'accounts.dart';
part 'icon_library.dart';
part 'views.dart';
part 'widget_editor.dart';
part 'reports.dart';
part 'transfer.dart';

part 'appearance.dart';

final appearance = ValueNotifier<Map<String, String>>({});
const weekdays = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];
String clock(int m) =>
    '${(m ~/ 60).toString().padLeft(2, "0")}:${(m % 60).toString().padLeft(2, "0")}';
String full(int day) => '${label(day)} ${dateOf(day).year}';

const green = Color(0xff14694f);
const palette = {
  0xff14694f: 'Зелёный',
  0xff006875: 'Бирюзовый',
  0xff2856ad: 'Синий',
  0xff6844ac: 'Фиолетовый',
  0xffa83268: 'Розовый',
  0xffb33530: 'Красный',
  0xffaa4d10: 'Оранжевый',
  0xff795904: 'Золотой',
  0xffaa2841: 'Коралловый',
  0xff8a552a: 'Медный',
  0xff627000: 'Лайм',
  0xff39753a: 'Травяной',
  0xff00755c: 'Мятный',
  0xff006982: 'Морской',
  0xff166795: 'Лазурный',
  0xff514fb0: 'Индиго',
  0xff8734ab: 'Сиреневый',
  0xff963482: 'Фуксия',
  0xff525f72: 'Стальной',
  0xff636363: 'Серый',
  0xff736054: 'Кофейный',
};
const symbols = [
  '🌱',
  '💧',
  '📚',
  '🚶',
  '🏃',
  '💪',
  '🧘',
  '🚲',
  '🍎',
  '🌙',
  '☀️',
  '🎯',
  '🎵',
  '🎨',
  '✍️',
  '❤️',
];

const widgets = MethodChannel('dev.ritm/widgets');
Future<void> refreshWidgets([Map<String, String>? committed]) async {
  final values = committed ?? appearance.value;
  try {
    await widgets.invokeMethod<void>('refresh', {
      'theme': values['theme'] ?? 'system',
      'accent':
          0xff000000 |
          (int.tryParse(values['accent'] ?? '', radix: 16) ?? 0x007aff),
      'amoled': values['amoled'] == '1',
    });
  } on MissingPluginException {
    debugPrint('Android bridge unavailable');
    return;
  } on PlatformException catch (e) {
    debugPrint('Widget refresh: $e');
  }
}

const ink = Color(0xff203b34);
const paper = Color(0xfff5f5f0);
const months = [
  'января',
  'февраля',
  'марта',
  'апреля',
  'мая',
  'июня',
  'июля',
  'августа',
  'сентября',
  'октября',
  'ноября',
  'декабря',
];
String label(int day) {
  final d = dateOf(day);
  return '${d.day} ${months[d.month - 1]}';
}

class Today extends StatefulWidget {
  final Store store;
  final Map<String, dynamic> session;
  final Future<void> Function()? reload;
  const Today(this.store, {super.key, this.session = const {}, this.reload});
  @override
  State<Today> createState() => _TodayState();
}

class _TodayState extends State<Today> with WidgetsBindingObserver {
  final revision = ValueNotifier(0);
  List<Habit>? items;
  Progression progress = Progression([], nowDay);
  Timer? syncTimer;
  bool syncing = false;
  int today = dayOf(DateTime.now());
  bool busy = false, loaded = false, searching = false;
  int tab = 0;
  int? details, filter;
  String query = '', group = 'По дням';
  int window = 30;
  late int month = boundary(nowDay, 2);
  Map<String, String> prefs = {};
  Store get db => widget.store;
  List<Habit> get active => (items ?? []).where((h) => !h.archived).toList();
  void paint(VoidCallback f) {
    if (mounted) setState(f);
  }

  void toast(String msg) {
    if (mounted) {
      ScaffoldMessenger.of(context)
        ..removeCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  Future<void> pref(String k, String v) async {
    await db.preference(k, v);
    paint(() => prefs[k] = v);
  }

  Future<void> quick(String? action) async {
    if (action == 'dev.ritm.NEW') {
      await add();
    }
    if (action == 'dev.ritm.MARK_ONE' && mounted) {
      final h = await showDialog<Habit>(
        context: context,
        builder: (ctx) => SimpleDialog(
          title: const Text('Отметить'),
          children: [
            if (active.isEmpty)
              const ListTile(title: Text('Пока нет привычек')),
            for (final h in active)
              ListTile(
                title: habitLabel(h),
                subtitle: Text('${h.count(today)} / ${h.goal}'),
                enabled: h.count(today) < h.goal,
                onTap: () => Navigator.pop(ctx, h),
              ),
          ],
        ),
      );
      if (h != null && mounted) change(h, today, h.count(today) + 1);
    }
  }

  static _TodayState? _channelOwner;
  late final Timer timer;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _channelOwner = this;
    widgets.setMethodCallHandler((call) async {
      if (call.method == 'marked' && call.arguments == widget.session['db']) {
        await update();
      }
      if (call.method == 'shortcut') await quick(call.arguments as String?);
    });
    timer = Timer.periodic(const Duration(seconds: 10), (_) => tick());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) update();
    });
  }

  void tick() {
    if (today != dayOf(DateTime.now()) && !busy) {
      update();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      update();
      queueSync();
    }
  }

  @override
  void dispose() {
    syncTimer?.cancel();
    if (_channelOwner == this) {
      _channelOwner = null;
      widgets.setMethodCallHandler(null);
    }
    revision.dispose();
    timer.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _tail = Future.value();
  Future<void> update([Future<void> Function()? write, VoidCallback? undo]) =>
      _tail = _tail.then((_) async {
        if (mounted) await _update(write, undo);
      });
  Future<void> _update([
    Future<void> Function()? write,
    VoidCallback? undo,
  ]) async {
    if (!mounted) return;
    busy = true;
    final messenger = ScaffoldMessenger.of(context)..removeCurrentSnackBar();
    try {
      if (write != null) await write();
      final data = await widget.store.read();
      try {
        prefs = await db.settings();
      } on UnsupportedError {
        prefs = {};
      }
      if (!mounted) return;
      unawaited(refreshWidgets(prefs));
      if (Platform.isAndroid && (!loaded || write != null)) {
        try {
          await schedule();
        } on MissingPluginException {
          debugPrint('Android bridge unavailable');
        } on PlatformException catch (e) {
          debugPrint(e.message);
        }
      }
      if (!loaded) {
        loaded = true;
        final initial = prefs['startMode'] == 'last'
            ? prefs['lastMode']
            : prefs['startMode'];
        viewMode = int.tryParse(initial ?? '')?.clamp(0, 2) ?? 0;
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          if (!mounted) return;
          try {
            if (Platform.isAndroid) {
              await quick(await widgets.invokeMethod<String>('quick'));
            }
          } on MissingPluginException {
            debugPrint('Android bridge unavailable');
            return;
          }
          if (mounted && prefs['link'] != null) unawaited(sync());
        });
      }
      if (!mounted) return;
      String notice = 'Отметка сохранена';
      for (final h in data) {
        final old = items?.where((v) => v.id == h.id).firstOrNull;
        if (old == null) continue;
        if (old.archived != h.archived) {
          notice = h.archived ? 'В архиве' : 'Привычка восстановлена';
          continue;
        }
        final n = h.streak(today);
        if (n > old.streak(today) &&
            const [3, 7, 14, 30, 60, 100, 365].contains(n)) {
          notice = '★ Серия · $n ${units[h.period]}';
        }
      }
      final next = Progression(data, nowDay);
      if (undo != null && next.xp > progress.xp) {
        final badge = next.medals
            .where(
              (m) =>
                  m.won &&
                  !progress.medals.any((b) => b.title == m.title && b.won),
            )
            .firstOrNull;
        final event = next.level > progress.level
            ? 'Уровень ${next.level}'
            : badge?.title ?? notice;
        notice = '$event · +${next.xp - progress.xp} XP';
      }
      setState(() {
        progress = next;
        items = data;
        if (!data.any((h) => h.id == details && !h.archived)) details = null;
        if (!data.any((h) => h.id == filter && !h.archived)) filter = null;
        today = dayOf(DateTime.now());
      });
      revision.value++;
      if (undo != null) {
        messenger.showSnackBar(
          SnackBar(
            persist: MediaQuery.accessibleNavigationOf(context),
            duration: const Duration(seconds: 3),
            content: Text(notice),
            action: SnackBarAction(label: 'Отменить', onPressed: undo),
          ),
        );
      }
      if (write != null && prefs['link'] != null) queueSync();
    } catch (e) {
      debugPrint('$e');
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: const Text('Ошибка базы данных'),
            action: SnackBarAction(
              label: 'Обновить',
              onPressed: () => update(),
            ),
          ),
        );
      }
    } finally {
      busy = false;
    }
  }

  Future<void> add() async {
    ScaffoldMessenger.of(context).removeCurrentSnackBar();
    final result = await _habitSheet(context);
    if (result != null && mounted) {
      await update(() async {
        var alarm = result.$8;
        if (alarm.isNotEmpty &&
            await widgets.invokeMethod<bool>('permission') != true) {
          alarm = '';
          toast('Уведомления отключены');
        }
        await widget.store.add(
          result.$1,
          result.$2,
          color: result.$3,
          icon: result.$4,
          period: result.$5,
          start: result.$6,
          extras: result.$7,
          alarm: alarm,
        );
      });
    }
  }

  Future<void> style(Habit h) async {
    ScaffoldMessenger.of(context).removeCurrentSnackBar();
    final result = await _habitSheet(context, h);
    if (result != null && mounted) {
      await update(() => widget.store.restyle(h.id, result.$3, result.$4));
    }
  }

  Future<void> pinWidget(int columns) async {
    try {
      if (await widgets.invokeMethod<bool>('pin', columns) == true) return;
    } on PlatformException catch (e) {
      debugPrint('Pin: $e');
    } on MissingPluginException {
      debugPrint('Android bridge unavailable');
      // Some launchers support only their own widget picker.
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Виджет на рабочем столе'),
        content: Text(
          'Удерживай свободное место на рабочем столе. Открой «Виджеты» и перетащи «Dotwave · ${columns == 2 ? "2×2" : "4×1"}» на экран. Нажми на название и выбери привычки.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Понятно'),
          ),
        ],
      ),
    );
  }

  final _effects = <int, int>{};
  void change(Habit h, int day, int next, {int step = 0}) {
    final delta = step != 0 ? step : next - h.count(day);
    if (delta == 0) return;
    late Habit before;
    late int old, value;
    bool changed = false;
    update(
      () async {
        final current = active.where((v) => v.id == h.id).firstOrNull;
        if (current == null) return;
        before = current;
        old = current.count(day);
        final goal = current.rule(day).goal;
        value = step != 0
            ? (goal == 1 ? 1 - old : (old + delta).clamp(0, goal))
            : next;
        if (old == value) return;
        await db.set(current, day, value);
        changed = true;
        if (!mounted) return;
        if (day == today && value > old) {
          _effects[h.id] = (_effects[h.id] ?? 0) + 1;
          if (value >= goal && old < goal && prefs['haptic'] != '0') {
            unawaited(HapticFeedback.lightImpact());
          }
        }
      },
      () {
        if (!changed) return;
        update(() async {
          final current = active.where((v) => v.id == h.id).firstOrNull;
          if (current == null || current.count(day) != value) return;
          if (before.events.isEmpty) {
            await db.set(current, day, old);
          } else {
            await db.restoreEvents(before, day, value);
          }
        });
      },
    );
  }

  Future<void> edit(Habit h, int day) async {
    final target = h.rule(day).goal;
    if (h.extras.containsKey('unit')) {
      final v = await number(
        context,
        h.count(day),
        limit: target,
        unit: h.extras['unit'],
      );
      if (v != null && mounted) change(h, day, v);
      return;
    }
    final value = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(
          '${h.name} · ${full(h.first(day))}${h.rule(day).period == 0 ? '' : ' — ${full(h.last(day))}'}',
        ),
        children: [
          for (int i = 0; i <= target; i++)
            ListTile(
              title: Text('$i из $target'),
              selected: h.count(day) == i,
              onTap: () => Navigator.pop(ctx, i),
            ),
        ],
      ),
    );
    if (value != null && mounted) change(h, day, value);
  }

  @override
  Widget build(BuildContext context) {
    final h = active.where((v) => v.id == details).firstOrNull;
    final list = active
        .where(
          (v) =>
              (category == null || v.extras['category'] == category) &&
              v.name.toLowerCase().contains(query.toLowerCase()),
        )
        .toList();
    final done = list.where((v) => v.count(today) >= v.goal).length;
    final compact =
        prefs['compact'] == '1' &&
        MediaQuery.textScalerOf(context).scale(16) <= 20;
    final home = CustomScrollView(
      key: PageStorageKey(('habits', viewMode, compact)),
      slivers: [
        SliverPersistentHeader(
          pinned: true,
          delegate: _TodayHeader(
            today,
            done,
            list.length,
            MediaQuery.textScalerOf(context).scale(16) / 16,
            prefs['summary'] != '0',
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 130),
          sliver: SliverList.list(
            children: [
              if (category != null ||
                  active.any((v) => v.extras['category'] != null))
                Wrap(
                  spacing: 6,
                  children: [
                    for (final c in <String?>{
                      null,
                      category,
                      ...active.map((v) => v.extras['category']),
                    })
                      ChoiceChip(
                        label: Text(c ?? 'Все'),
                        selected: category == c,
                        onSelected: (_) => paint(() => category = c),
                      ),
                  ],
                ),
              AnimatedSize(
                alignment: Alignment.topCenter,
                duration: _motionTime(context, 250),
                curve: _settle,
                child: searching
                    ? TextField(
                        autofocus: true,
                        onChanged: (s) => paint(() => query = s),
                        decoration: const InputDecoration(
                          hintText: 'Найти привычку',
                          prefixIcon: Icon(Icons.search),
                        ),
                      )
                    : const SizedBox(width: double.infinity),
              ),
              const SizedBox(height: 8),
              if (items == null)
                const LinearProgressIndicator()
              else if (list.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        Icon(
                          Icons.spa_outlined,
                          color: Theme.of(context).colorScheme.primary,
                          size: 42,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          query.isEmpty
                              ? 'С чего начнём?'
                              : 'Ничего не найдено',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: add,
                          icon: const Icon(Icons.add),
                          label: const Text('Создать привычку'),
                        ),
                        if (active.isEmpty)
                          TextButton(
                            onPressed: () => transfer(false),
                            child: const Text('Восстановить из копии'),
                          ),
                      ],
                    ),
                  ),
                )
              else ...[
                if (viewMode == 1)
                  fiveDays(list)
                else if (viewMode == 2)
                  monthsView(list)
                else if (!compact)
                  for (final v in list)
                    Builder(key: ValueKey(v.id), builder: (_) => card(v, today))
                else
                  for (int i = 0; i < list.length; i += 2)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: card(list[i], today, small: true)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: i + 1 < list.length
                              ? card(list[i + 1], today, small: true)
                              : const SizedBox(),
                        ),
                      ],
                    ),
              ],
            ],
          ),
        ),
      ],
    );
    void back() => paint(() {
      if (details != null) {
        details = null;
      } else if (tab != 0) {
        tab = 0;
      } else {
        searching = false;
        query = '';
      }
    });
    Widget frame(Widget screen, {Habit? h, int section = 0}) => Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        toolbarHeight: 58,
        title: h == null && section == 0
            ? null
            : Text(h?.name ?? ['Привычки', 'Аналитика', 'Настройки'][section]),
        leadingWidth: 64,
        leading: Center(
          child: h == null && section == 0
              ? IconButton.filledTonal(
                  tooltip: 'Настройки',
                  icon: const Icon(Icons.settings_outlined),
                  onPressed: () => paint(() => tab = 2),
                )
              : BackButton(onPressed: back),
        ),
        actions: [
          if (h != null)
            IconButton(
              icon: const Icon(Icons.more_vert),
              onPressed: () => menu(h),
            )
          else if (section == 0) ...[
            IconButton.filledTonal(
              tooltip: 'Поиск',
              icon: _Swap(
                searching,
                Icon(searching ? Icons.close : Icons.search),
              ),
              onPressed: () => paint(() {
                query = '';
                searching = !searching;
              }),
            ),
            PopupMenuButton<String>(
              tooltip: 'Вид и порядок',
              icon: const Icon(Icons.filter_list_rounded),
              style: IconButton.styleFrom(
                backgroundColor: Theme.of(context)
                    .colorScheme
                    .secondaryContainer,
              ),
              onSelected: (v) {
                if (v == 'sort') {
                  reorder();
                } else {
                  pref('compact', v);
                }
              },
              itemBuilder: (_) => [
                for (final n in [1, 2])
                  CheckedPopupMenuItem<String>(
                    value: n == 2 ? '1' : '0',
                    checked: (prefs['compact'] == '1') == (n == 2),
                    child: Text(
                      n == 1 ? '1 привычка в ряду' : '2 привычки в ряду',
                    ),
                  ),
                const PopupMenuDivider(),
                const PopupMenuItem(
                  value: 'sort',
                  child: Text('Изменить порядок'),
                ),
              ],
            ),
            IconButton.filledTonal(
              tooltip: 'Аналитика',
              onPressed: () => paint(() => tab = 1),
              icon: const Icon(Icons.insights_rounded),
            ),
            IconButton.filled(
              tooltip: 'Новая привычка',
              style: IconButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.primary,
                foregroundColor: Theme.of(context).colorScheme.onPrimary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(32),
                ),
              ),

              onPressed: add,
              icon: Icon(
                Icons.add,
                color: Theme.of(context).colorScheme.onPrimary,
              ),
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
      body: SafeArea(child: screen),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton:
          section == 0 && h == null && active.isNotEmpty && !searching
          ? switchViews()
          : null,
    );

    final secondaryKey = ValueKey((tab, h?.id));
    final reduce = MediaQuery.disableAnimationsOf(context);
    Page<void> page(LocalKey key, Widget child) =>
        _MotionPage(key: key, child: child, reduced: reduce);
    return PopScope(
      canPop: h == null && tab == 0 && !searching,
      onPopInvokedWithResult: (popped, result) {
        if (!popped) back();
      },
      child: Navigator(
        pages: [
          page(const ValueKey('home'), frame(_ModeBody(viewMode, home))),
          if (h != null)
            page(secondaryKey, frame(journal(h), h: h))
          else if (tab != 0)
            page(
              secondaryKey,
              frame(tab == 1 ? analytics() : settings(), section: tab),
            ),
        ],
        onDidRemovePage: (removed) {
          if (removed.key == ValueKey((tab, details)) &&
              (tab != 0 || details != null)) {
            back();
          }
        },
      ),
    );
  }

  int historyPage = 0, viewMode = 0;
  int? overviewMonth;
  String? category;
  Widget grid(
    Habit h,
    int day, {
    bool small = false,
    bool wide = false,
    bool journalView = false,
    Map<String, String>? options,
  }) {
    const rows = 7;
    final cols = wide ? 30 : 10;
    final shift = !journalView && h.period == 0 ? 7 - dateOf(day).weekday : 0;
    final dates = List.filled(rows * cols, day + 1);
    var cursor = journalView
        ? h.previous(day, historyPage * dates.length)
        : day;
    for (var i = dates.length - 1 - shift; i >= 0; i--) {
      dates[i] = cursor;
      if (cursor >= h.start) cursor = h.first(cursor) - 1;
    }
    if (!journalView &&
        shift == 0 &&
        dates.first >= h.start &&
        dates.reversed.every((d) => h.count(d) >= h.rule(d).goal)) {
      dates.setRange(0, dates.length - rows, dates, rows);
      dates.fillRange(dates.length - rows, dates.length, day + 1);
    }
    if (!journalView) {
      final opts = options ?? prefs;
      return HomeMatrix(
        days: dates,
        habit: h,
        today: day,
        onOpen: (d) => point(h, d),
        pulse: _effects[h.id] ?? 0,
        tone: habitAccent(h, Theme.of(context).colorScheme),
        square: opts["shape"] == "square",
        large: opts["size"] == "large",
      );
    }
    return Column(
      children: [
        if (journalView)
          Row(
            children: [
              IconButton(
                tooltip: 'Предыдущие периоды',
                onPressed: cursor < h.start
                    ? null
                    : () => paint(() => historyPage++),
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Column(
                  children: [
                    const Text('История прогресса'),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '${full(math.max(h.start, cursor + 1))} – ${full(dates.last)}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Следующие периоды',
                onPressed: historyPage == 0
                    ? null
                    : () => paint(() => historyPage--),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
        for (int r = 0; r < rows; r++)
          Row(
            children: [
              for (int c = 0; c < cols; c++)
                cell(
                  h,
                  dates[c * rows + r],
                  day,
                  small || wide,
                  options ?? prefs,
                ),
            ],
          ),
      ],
    );
  }

  Widget card(
    Habit h,
    int day, {
    bool small = false,
    bool journalView = false,
    Map<String, String>? sample,
  }) {
    final opts = sample ?? prefs;
    final airy = opts['density'] == 'air', dense = opts['density'] == 'dense';
    final showGrid = journalView || opts['matrix'] != '0';
    final large = MediaQuery.textScalerOf(context).scale(16) > 20;
    final wide = !small && !journalView;
    // Keep the touch targets at 48 even when the visible controls are smaller.
    final headerSize = dense
        ? 32.0
        : airy
        ? 38.0
        : 34.0;
    final inset = wide ? (48 - headerSize) / 2 : 0.0;
    final value = h.count(day), complete = value >= h.goal;
    final scheme = Theme.of(context).colorScheme;
    final accent = habitAccent(h, scheme), foreground = contrastInk(accent);
    final controls = _Press(
      child: SizedBox(
        height: large ? 64 : 48,
        child: Row(
          children: [
            if (h.goal > 1)
              SizedBox(
                width: 48,
                child: IconButton(
                  padding: EdgeInsets.zero,
                  tooltip: 'Уменьшить',
                  color: accent,
                  onPressed: value == 0
                      ? null
                      : () => change(h, day, value - 1, step: -1),
                  icon: const Icon(Icons.remove),
                ),
              ),
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: wide && !large ? Size(48, headerSize) : null,
                  tapTargetSize: wide ? MaterialTapTargetSize.padded : null,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  backgroundColor: accent,
                  foregroundColor: foreground,
                  disabledBackgroundColor: accent,
                  disabledForegroundColor: foreground,
                ),
                onPressed: h.extras.containsKey('unit')
                    ? () => edit(h, day)
                    : complete && h.goal > 1
                    ? null
                    : () => change(h, day, complete ? 0 : value + 1, step: 1),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (wide && h.goal > 1) ...[
                      SizedBox.square(
                        dimension: airy ? 22 : 17,
                        child: _Physics(
                          value / h.goal,
                          (v, _, _) => _Ring(v, foreground),
                          kind: _Spring.slide,
                        ),
                      ),
                      const SizedBox(width: 4),
                    ],
                    Flexible(
                      child: _Swap(
                        value,
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            h.extras.containsKey('unit')
                                ? '$value / ${h.goal} ${h.extras['unit']}'
                                : h.goal == 1
                                ? (complete
                                      ? '✓ Готово'
                                      : h.extras['quit'] == '1'
                                      ? 'Устоял'
                                      : 'Отметить')
                                : '$value / ${h.goal}  ${complete ? "✓" : "＋"}',
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
    final periodLabel = ['за день', 'за неделю', 'за месяц'][h.period];
    final numeric = opts['numbers'] != '0' || !showGrid;
    final info = [
      if (numeric) '$value из ${h.goal} $periodLabel',
      if (opts['streak'] == '1') 'Серия · ${h.streak(day)} ${units[h.period]}',
    ].join('  ·  ');
    final streak = Text(
      opts['streak'] == '0'
          ? '$value из ${h.goal} $periodLabel'
          : 'Серия · ${h.streak(day)} ${units[h.period]}',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.bodySmall,
    );
    return _Press(
      key: ValueKey(h.id),
      factor: .987,
      child: Card(
        clipBehavior: Clip.antiAlias,
        margin: EdgeInsets.only(bottom: dense ? 8 : 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        color: airy ? scheme.surfaceContainerHigh : scheme.surfaceContainer,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onLongPress: () => menu(h),
          onTap: journalView ? null : () => openHabit(h),
          child: _Sheen(
            radius: 20,
            tint: dense ? null : Color(h.color),
            child: Padding(
              padding: wide
                  ? EdgeInsets.symmetric(
                      horizontal: (dense ? 12 : 16) - inset,
                      vertical: airy ? 8 : 0,
                    )
                  : EdgeInsets.all(small ? 9 : 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: wide && !large && !airy && opts['streak'] != '1'
                        ? 48
                        : null,
                    child: Row(
                      children: [
                        Tooltip(
                          message: 'Цвет и значок',
                          child: _Press(
                            child: InkWell(
                              onTap: () => style(h),
                              child: Padding(
                                padding: EdgeInsets.all(inset),
                                child: Container(
                                  width: wide
                                      ? headerSize
                                      : small
                                      ? 32
                                      : 48,
                                  height: wide ? headerSize : 48,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: scheme.surfaceContainerHighest,
                                    borderRadius: BorderRadius.circular(32),
                                  ),
                                  child: habitGlyph(
                                    h.icon,
                                    accent,
                                    small
                                        ? 18
                                        : wide
                                        ? 19
                                        : 24,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        SizedBox(
                          width: wide
                              ? 3
                              : small
                              ? 6
                              : 11,
                        ),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                h.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: small
                                      ? 15
                                      : wide
                                      ? (dense ? 14 : 16)
                                      : dense
                                      ? 16
                                      : 18,
                                  color: scheme.onSurface,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              if (wide && info.isNotEmpty)
                                Text(
                                  info,
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(
                                        fontSize: 11,
                                        color: scheme.onSurfaceVariant,
                                        fontFeatures: const [
                                          ui.FontFeature.tabularFigures(),
                                        ],
                                      ),
                                  maxLines: large || opts['streak'] == '1'
                                      ? 3
                                      : 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                            ],
                          ),
                        ),
                        if (wide) ...[
                          if (h.goal == 1 && !h.extras.containsKey('unit'))
                            _Press(
                              child: IconButton(
                                tooltip: complete
                                    ? 'Снять отметку'
                                    : 'Отметить',
                                onPressed: () =>
                                    change(h, day, complete ? 0 : 1, step: 1),
                                style: IconButton.styleFrom(
                                  padding: EdgeInsets.zero,
                                  minimumSize: Size.square(headerSize),
                                  fixedSize: Size.square(headerSize),
                                  tapTargetSize: MaterialTapTargetSize.padded,
                                  shape: const CircleBorder(),
                                  backgroundColor: accent,
                                  foregroundColor: foreground,
                                ),
                                icon: _Sheen(
                                  radius: 100,
                                  child: Center(
                                    child: _Check(
                                      _effects[h.id] ?? 0,
                                      complete,
                                      Icon(
                                        complete
                                            ? Icons.done_all_rounded
                                            : Icons.done_rounded,
                                        size: 20,
                                        color: foreground,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            )
                          else if (!large)
                            SizedBox(width: 116, child: controls),
                        ] else
                          SizedBox(
                            width: small ? 25 : 38,
                            child: IconButton(
                              padding: EdgeInsets.zero,
                              tooltip: 'Действия',
                              onPressed: () => menu(h),
                              icon: const Icon(Icons.more_vert),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (wide) ...[
                    if (large && (h.goal > 1 || h.extras.containsKey("unit")))
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: inset),
                        child: controls,
                      ),
                    if (showGrid) ...[
                      if (airy) const SizedBox(height: 6),
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: inset),
                        child: grid(h, day, wide: true, options: opts),
                      ),
                      const SizedBox(height: 6),
                    ],
                  ] else ...[
                    streak,
                    if (showGrid) ...[
                      const SizedBox(height: 8),
                      grid(
                        h,
                        day,
                        small: small,
                        journalView: journalView,
                        options: opts,
                      ),
                    ],
                    const SizedBox(height: 12),
                    controls,
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Color habitAccent(Habit h, ColorScheme scheme) =>
      scheme.brightness == Brightness.dark
      ? Color.lerp(Color(h.color), Colors.white, .45)!
      : Color(h.color);
  Color contrastInk(Color color) =>
      color.computeLuminance() > .179 ? Colors.black : Colors.white;

  Future<void> point(Habit h, int d) async {
    final events = h.events.where((e) {
      final date = e['day'] as int;
      return date >= h.first(d) && date <= h.last(d);
    });
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              title: Text(
                h.period == 0
                    ? full(d)
                    : '${full(h.first(d))} – ${full(h.last(d))}',
              ),
              subtitle: Text('${h.count(d)} из ${h.rule(d).goal}'),
              trailing: const Icon(Icons.edit_outlined),
              onTap: () {
                Navigator.pop(ctx);
                edit(h, d);
              },
            ),
            for (final e in events)
              ListTile(
                title: Text(
                  e['note'] == '' ? 'Выполнено' : e['note'] as String,
                ),
                subtitle: Text(full(e['day'] as int)),
                onTap: () {
                  Navigator.pop(ctx);
                  logDialog(h, entry: e);
                },
              ),
            if (events.isEmpty)
              const ListTile(title: Text('За этот период записей нет')),
          ],
        ),
      ),
    );
  }

  Widget cell(Habit h, int d, int day, bool small, Map<String, String> opts) {
    final scheme = Theme.of(context).colorScheme;
    final tone = habitAccent(h, scheme);
    final target = h.rule(d).goal;
    final active = d >= h.start && d <= day;
    final v = active ? h.count(d) : 0;
    final dot = Container(
      margin: EdgeInsets.all(
        (small ? 1.0 : 2.0) * (opts["size"] == "large" ? .45 : 1),
      ),
      decoration: BoxDecoration(
        shape: opts['shape'] == 'square' ? BoxShape.rectangle : BoxShape.circle,
        borderRadius: opts['shape'] == 'square'
            ? BorderRadius.circular(small ? 2 : 5)
            : null,
        border: d == day ? Border.all(color: tone, width: small ? 1 : 2) : null,
        color: !active
            ? tone.withValues(alpha: .20)
            : Color.lerp(
                scheme.surfaceContainerLow,
                tone,
                .28 + .72 * (v / target).clamp(0, 1),
              ),
      ),
      child: small && v > 0 && v < target
          ? Center(
              child: FractionallySizedBox(
                widthFactor: .65,
                heightFactor: .2,
                child: ColoredBox(color: contrastInk(tone)),
              ),
            )
          : small || v == 0
          ? null
          : Icon(
              v >= target ? Icons.check : Icons.remove,
              size: small ? 7 : 13,
              color: v * 2 >= target ? contrastInk(tone) : scheme.onSurface,
            ),
    );
    return Expanded(
      child: AspectRatio(
        aspectRatio: 1,
        child: Semantics(
          label: active ? '${label(d)}, $v из $target' : null,
          child: InkWell(
            onTap: active ? () => point(h, d) : null,
            child: d == day
                ? _LiveDot(
                    key: ValueKey((h.id, d)),
                    value: _effects[h.id] ?? 0,
                    child: dot,
                  )
                : dot,
          ),
        ),
      ),
    );
  }
}

class NewHabit extends StatefulWidget {
  final Habit? habit;
  final ScrollController? controller;
  const NewHabit({super.key, this.habit, this.controller});
  @override
  State<NewHabit> createState() => _NewHabitState();
}

class _NewHabitState extends State<NewHabit> {
  Future<void> pickIcon() async {
    final result = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => IconLibrary(icon, Color(color))),
    );
    if (result != null && mounted) setState(() => icon = result);
  }

  late String name = widget.habit?.name ?? '';
  late int goal = widget.habit?.goal ?? 1;
  String description = '', group = '', unit = '', alarm = '';
  bool quit = false;
  int tracking = 0;
  int period = 0, start = nowDay;
  late int color = widget.habit?.color ?? palette.keys.first;
  late String icon = widget.habit?.icon ?? symbols.first;
  @override
  Widget build(BuildContext context) => Dialog.fullscreen(
    child: Scaffold(
      appBar: AppBar(
        leading: CloseButton(onPressed: () => Navigator.pop(context)),
        title: FittedBox(
          child: Text(
            widget.habit == null ? 'Новая привычка' : 'Цвет и значок',
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                controller: widget.controller,
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (widget.habit == null) ...[
                      Center(
                        child: Column(
                          children: [
                            CircleAvatar(
                              radius: 38,
                              backgroundColor: Color(color)
                                  .withValues(alpha: .18),
                              child: _Swap(
                                icon,
                                habitGlyph(icon, Color(color), 38),
                              ),
                            ),
                            TextButton.icon(
                              icon: const Icon(Icons.edit_outlined),
                              label: const Text('Изменить значок'),
                              onPressed: pickIcon,
                            ),
                          ],
                        ),
                      ),
                      TextField(
                        maxLength: 35,
                        decoration: const InputDecoration(
                          labelText: 'Название',
                          hintText: 'Например, прогулка',
                        ),
                        onChanged: (v) => setState(() => name = v.trim()),
                      ),
                      const Text('Период цели'),
                      Wrap(
                        spacing: 4,
                        children: [
                          for (var i = 0; i < 3; i++)
                            ChoiceChip(
                              label: Text(periods[i]),
                              selected: period == i,
                              onSelected: (_) => setState(() => period = i),
                            ),
                        ],
                      ),
                      const Text('Количество'),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final n in [1, 4, 8])
                            ChoiceChip(
                              label: Text(
                                n == 1
                                    ? '1 раз'
                                    : '$n ${n == 4 ? "раза" : "раз"}',
                              ),
                              selected: n == goal,
                              onSelected: (_) => setState(() {
                                goal = n;
                                if (tracking != 2) tracking = n == 1 ? 0 : 1;
                              }),
                            ),
                          TextButton(
                            onPressed: () async {
                              final v = await number(context, goal);
                              if (v != null && mounted) {
                                setState(() {
                                  goal = v;
                                  if (tracking != 2) tracking = v == 1 ? 0 : 1;
                                });
                              }
                            },
                            child: Text(
                              [1, 4, 8].contains(goal)
                                  ? 'Другое'
                                  : 'Цель · $goal',
                            ),
                          ),
                        ],
                      ),
                      TextButton(
                        onPressed: () async {
                          final v = await pickDay(
                            context,
                            start,
                            dayOf(DateTime(1970)),
                          );
                          if (v != null && mounted) setState(() => start = v);
                        },
                        child: Text('Начало · ${full(start)}'),
                      ),
                      TextField(
                        decoration: const InputDecoration(
                          labelText: 'Описание',
                        ),
                        maxLength: 180,
                        onChanged: (v) => description = v.trim(),
                      ),
                      TextField(
                        decoration: const InputDecoration(
                          labelText: 'Категория',
                        ),
                        maxLength: 32,
                        onChanged: (v) => group = v.trim(),
                      ),
                      const Text('Тип привычки'),
                      Wrap(
                        spacing: 6,
                        children: [
                          for (final q in [false, true])
                            ChoiceChip(
                              label: Text(q ? 'Бросить' : 'Создать'),
                              selected: quit == q,
                              onSelected: (_) => setState(() => quit = q),
                            ),
                        ],
                      ),
                      if (quit)
                        const Text(
                          'Отмечайте каждый период, когда удалось воздержаться.',
                        ),
                      const Text('Учёт'),
                      Wrap(
                        spacing: 6,
                        children: [
                          for (int i = 0; i < 3; i++)
                            ChoiceChip(
                              label: Text(
                                ['Да / Нет', 'Счётчик', 'Измерение'][i],
                              ),
                              selected: tracking == i,
                              onSelected: (_) => setState(() {
                                tracking = i;
                                goal = i == 0 ? 1 : math.max(2, goal);
                              }),
                            ),
                        ],
                      ),
                      if (tracking == 2)
                        TextField(
                          maxLength: 12,
                          decoration: const InputDecoration(
                            labelText: 'Единица (мин, км…)',
                          ),
                          onChanged: (v) => unit = v.trim(),
                        ),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Напоминание'),
                        subtitle: Text(alarmLabel(alarm)),
                        onTap: () async {
                          final t = await showTimePicker(
                            context: context,
                            initialTime: const TimeOfDay(hour: 20, minute: 0),
                          );
                          if (t != null && mounted) {
                            setState(
                              () => alarm = '${t.hour * 60 + t.minute}:1234567',
                            );
                          }
                        },
                        trailing: alarm.isEmpty
                            ? const Icon(Icons.alarm)
                            : IconButton(
                                onPressed: () => setState(() => alarm = ''),
                                icon: const Icon(Icons.close),
                              ),
                      ),
                    ] else
                      Text(
                        name,
                        style: TextStyle(
                          color: Color(color),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    const SizedBox(height: 12),
                    Text('Цвет · ${palette[color]}'),
                    Wrap(
                      children: [
                        for (final c in palette.keys)
                          IconButton(
                            tooltip: palette[c],
                            isSelected: c == color,
                            onPressed: () => setState(() => color = c),
                            icon: CircleAvatar(
                              radius: 16,
                              backgroundColor: Color(c),
                              child: c == color
                                  ? const Icon(
                                      Icons.check,
                                      size: 20,
                                      color: Colors.white,
                                    )
                                  : null,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ListTile(
                      leading: habitGlyph(icon, Color(color), 24),
                      title: const Text('Все значки'),
                      subtitle: const Text('Векторные и эмодзи'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: pickIcon,
                    ),
                    Wrap(
                      children: [
                        for (final s in symbols)
                          IconButton(
                            isSelected: s == icon,
                            style: IconButton.styleFrom(
                              backgroundColor: s == icon
                                  ? Color(color).withValues(alpha: .16)
                                  : null,
                              side: s == icon
                                  ? BorderSide(color: Color(color), width: 2)
                                  : null,
                            ),
                            onPressed: () => setState(() => icon = s),
                            icon: Text(s, style: const TextStyle(fontSize: 22)),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Назад'),
                  ),
                  FilledButton(
                    onPressed: name.isEmpty
                        ? null
                        : () => Navigator.pop(context, (
                            name,
                            goal,
                            color,
                            icon,
                            period,
                            start,
                            <String, String>{
                              if (description.isNotEmpty)
                                'description': description,
                              if (group.isNotEmpty) 'category': group,
                              if (quit) 'quit': '1',
                              if (tracking == 2)
                                'unit': unit.isEmpty ? 'ед.' : unit,
                            },
                            alarm,
                          )),
                    child: Text(
                      widget.habit == null ? 'Добавить' : 'Сохранить',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
