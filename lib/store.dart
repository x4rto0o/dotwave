import 'dart:convert';
import 'dart:math';

import 'package:sqflite/sqflite.dart';

int dayOf(DateTime date) =>
    DateTime.utc(date.year, date.month, date.day).millisecondsSinceEpoch ~/
    86400000;
DateTime dateOf(int d) =>
    DateTime.fromMillisecondsSinceEpoch(d * 86400000, isUtc: true);
int get nowDay => dayOf(DateTime.now());
int get stamp => DateTime.now().millisecondsSinceEpoch;
final _random = Random.secure();
String uid() => List.generate(
  16,
  (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
).join();
const periods = ['День', 'Неделя', 'Месяц'];
const units = ['дн.', 'нед.', 'мес.'];
typedef RowData = Map<String, Object?>;
typedef Rule = ({int from, int goal, int period});
int boundary(int d, int p, [int offset = 0]) {
  final dt = dateOf(d);
  return switch (p) {
    1 => d - dt.weekday + 1 + offset * 7,
    2 => dayOf(DateTime.utc(dt.year, dt.month + offset)),
    _ => d + offset,
  };
}

List<Rule> decodeRules(String raw) => [
  for (final a in jsonDecode(raw) as List)
    (from: a[0] as int, goal: a[1] as int, period: a[2] as int),
];
String encodeRules(List<Rule> rules) => jsonEncode([
  for (final r in rules) [r.from, r.goal, r.period],
]);

Map<String, String> decodeExtras(String raw) =>
    Map<String, String>.from(jsonDecode(raw) as Map);

class Habit {
  final Map<String, String> extras;
  final int id, start, color;
  final String name, icon;
  final List<Rule> rules;
  final bool archived;
  final String alarm;
  final Map<int, int> history = {};
  final List<RowData> events = [];
  Habit(
    this.id,
    this.name,
    int target,
    this.start, {
    this.color = 0xff14694f,
    this.icon = '🌱',
    this.archived = false,
    this.alarm = '',
    this.extras = const {},
    List<Rule>? schedule,
  }) : rules = schedule ?? [(from: start, goal: target, period: 0)];
  Rule rule(int day) =>
      rules.lastWhere((r) => r.from <= day, orElse: () => rules.first);
  int get goal => rule(nowDay).goal;
  int get period => rule(nowDay).period;
  int first(int day) {
    final r = rule(day);
    return max(r.from, boundary(day, r.period));
  }

  int last(int day) {
    final next = rules.where((r) => r.from > day).firstOrNull;
    return min(boundary(day, rule(day).period, 1), next?.from ?? 10000000) - 1;
  }

  int count(int day) {
    if (day < start) return 0;
    final end = last(day);
    var n = 0;
    for (var d = first(day); d <= end; d++) {
      n += history[d] ?? 0;
    }
    return n;
  }

  int streak(int today) {
    var d = today, n = 0;
    if (count(d) < rule(d).goal) d = first(d) - 1;
    while (d >= start &&
        rule(d).period == rule(today).period &&
        count(d) >= rule(d).goal) {
      n++;
      d = first(d) - 1;
    }
    return n;
  }

  int get best {
    var peak = 0, run = 0, prev = -1, kind = -1;
    final starts = history.keys.map(first).toSet().toList()..sort();
    for (final d in starts) {
      if (prev != d - 1 || kind != rule(d).period) run = 0;
      run = count(d) >= rule(d).goal ? run + 1 : 0;
      peak = max(peak, run);
      prev = last(d);
      kind = rule(d).period;
    }
    return peak;
  }

  int previous(int day, int n) {
    var d = day;
    for (var i = 0; i < n; i++) {
      d = first(d) - 1;
      if (d < start) return start - 1;
    }
    return d;
  }
}

Future<void> migrate(Database db) async {
  for (final spec in [
    "uuid TEXT",
    "rules TEXT",
    "alarm TEXT NOT NULL DEFAULT ''",
    "archived INTEGER NOT NULL DEFAULT 0",
    "rank INTEGER NOT NULL DEFAULT 0",
    "changed INTEGER NOT NULL DEFAULT 0",
    "removed INTEGER NOT NULL DEFAULT 0",
  ]) {
    await db.execute('ALTER TABLE habit ADD COLUMN $spec');
  }
  await db.execute('CREATE UNIQUE INDEX habit_uuid ON habit(uuid)');
  await db.execute(
    "CREATE TABLE log(id TEXT PRIMARY KEY,habit INTEGER NOT NULL REFERENCES habit(id) ON DELETE CASCADE, day INTEGER NOT NULL, minute INTEGER, note TEXT NOT NULL DEFAULT '', changed INTEGER NOT NULL, removed INTEGER NOT NULL DEFAULT 0)",
  );
  await db.execute('CREATE INDEX log_day ON log(habit,day,removed)');
  await db.execute('CREATE TABLE prefs(k TEXT PRIMARY KEY,v TEXT NOT NULL)');
  for (final row in await db.query('habit')) {
    await db.update(
      'habit',
      {
        'uuid': uid(),
        'rank': -(row['id'] as int),
        'rules': jsonEncode([
          [row['start'], row['goal'], 0],
        ]),
        'changed': stamp,
      },
      where: 'id=?',
      whereArgs: [row['id']],
    );
  }
  final batch = db.batch();
  for (final row in await db.query('entry')) {
    for (var i = 0; i < (row['value'] as int); i++) {
      batch.insert('log', {
        'id': uid(),
        'habit': row['habit'],
        'day': row['day'],
        'changed': stamp,
      });
    }
  }
  await batch.commit(noResult: true);
  await db.execute('DROP TABLE entry');
}

class Store {
  final Database db;
  Store(this.db);
  static Future<Store> open({String path = 'ritm.db'}) async {
    return Store(
      await openDatabase(
        path,
        version: 4,
        onUpgrade: (db, oldVersion, newVersion) async {
          if (oldVersion < 2) await addStyleColumns(db);
          if (oldVersion < 3) await migrate(db);
          await db.execute(
            "ALTER TABLE habit ADD COLUMN extras TEXT NOT NULL DEFAULT '{}'",
          );
        },
        onConfigure: (db) => db.execute('PRAGMA foreign_keys=ON'),
        onCreate: (db, version) async {
          await db.execute(
            'CREATE TABLE habit(id INTEGER PRIMARY KEY, name TEXT NOT NULL CHECK(length(trim(name))>0), goal INTEGER NOT NULL CHECK(goal>0), start INTEGER NOT NULL)',
          );
          await db.execute(
            'CREATE TABLE entry(habit INTEGER REFERENCES habit(id), day INTEGER NOT NULL, value INTEGER NOT NULL CHECK(value>0), PRIMARY KEY(habit,day))',
          );
          await addStyleColumns(db);
          await migrate(db);
          await db.execute(
            "ALTER TABLE habit ADD COLUMN extras TEXT NOT NULL DEFAULT '{}'",
          );
        },
      ),
    );
  }

  static Future<void> addStyleColumns(Database db) async {
    await db.execute(
      "ALTER TABLE habit ADD COLUMN icon TEXT NOT NULL DEFAULT '🌱'",
    );
    await db.execute(
      'ALTER TABLE habit ADD COLUMN color INTEGER NOT NULL DEFAULT 4279527759',
    );
  }

  Future<void> restyle(int id, int color, String icon) async {
    await db.update(
      'habit',
      {'color': color, 'icon': icon, 'changed': stamp},
      where: 'id=?',
      whereArgs: [id],
    );
  }

  Future<List<Habit>> read() async => db.transaction((tx) async {
    final map = <int, Habit>{};
    for (final r in await tx.query(
      'habit',
      where: 'removed=0',
      orderBy: 'rank,id DESC',
    )) {
      final id = r['id'] as int;
      map[id] = Habit(
        id,
        r['name'] as String,
        r['goal'] as int,
        r['start'] as int,
        color: r['color'] as int,
        icon: r['icon'] as String,
        schedule: decodeRules(r['rules'] as String),
        archived: r['archived'] == 1,
        alarm: r['alarm'] as String,
        extras: decodeExtras(r['extras'] as String),
      );
    }
    for (final e in await tx.query(
      'log',
      where: 'removed=0',
      orderBy: 'day DESC, minute DESC, rowid DESC',
    )) {
      final h = map[e['habit']];
      if (h == null) continue;
      h.events.add(e);
      h.history.update(e['day'] as int, (v) => v + 1, ifAbsent: () => 1);
    }
    return map.values.toList();
  });
  Future<void> add(
    String name,
    int goal, {
    int color = 0xff14694f,
    String icon = '🌱',
    int period = 0,
    int? start,
    Map<String, String> extras = const {},
    String alarm = '',
  }) async {
    final d = start ?? nowDay;
    if (name.trim().isEmpty ||
        goal < 1 ||
        goal > 999 ||
        period < 0 ||
        period > 2 ||
        d > nowDay) {
      throw ArgumentError();
    }
    await db.insert('habit', {
      'name': name.trim(),
      'extras': jsonEncode(extras),
      'alarm': alarm,
      'color': color,
      'icon': icon,
      'goal': goal,
      'start': d,
      'uuid': uid(),
      'rank': -stamp,
      'changed': stamp,
      'rules': jsonEncode([
        [d, goal, period],
      ]),
    });
  }

  Future<void> set(Habit habit, int day, int value) async {
    if (day < habit.start ||
        day > nowDay ||
        value < 0 ||
        value > habit.rule(day).goal) {
      throw RangeError('Дата или значение вне диапазона');
    }
    await db.transaction((tx) async {
      final logs = await tx.query(
        'log',
        where: 'habit=? AND day BETWEEN ? AND ? AND removed=0',
        whereArgs: [habit.id, habit.first(day), habit.last(day)],
        orderBy: 'day DESC,minute DESC,rowid DESC',
      );
      if (logs.length != habit.count(day)) {
        throw StateError('Запись уже изменена');
      }
      for (final e in logs.take(max(0, logs.length - value))) {
        await tx.update(
          'log',
          {'removed': 1, 'changed': stamp, 'note': ''},
          where: 'id=?',
          whereArgs: [e['id']],
        );
      }
      for (var i = logs.length; i < value; i++) {
        await tx.insert('log', event(habit.id, day));
      }
    });
  }
}

RowData event(int id, int day, {String note = '', int? minute}) {
  final now = DateTime.now();
  return {
    'id': uid(),
    'habit': id,
    'day': day,
    'minute': minute ?? (day == nowDay ? now.hour * 60 + now.minute : null),
    'note': note,
    'changed': stamp,
  };
}

extension Library on Store {
  Future<void> savePreferences(Map<String, String> values) async {
    final batch = db.batch();
    values.forEach(
      (key, value) => batch.insert('prefs', {
        'k': key,
        'v': value,
      }, conflictAlgorithm: ConflictAlgorithm.replace),
    );
    await batch.commit(noResult: true);
  }

  Future<Map<String, String>> settings() async => {
    for (final r in await db.query('prefs')) r['k'] as String: r['v'] as String,
  };
  Future<void> preference(String k, String v) async {
    await db.insert('prefs', {
      'k': k,
      'v': v,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> patch(Habit h, RowData values) async {
    await db.update(
      'habit',
      {...values, 'changed': stamp},
      where: 'id=?',
      whereArgs: [h.id],
    );
  }

  Future<void> revise(
    Habit h,
    String name,
    int goal,
    int period,
    Map<String, String> extras,
  ) async {
    final rules = h.rules.where((r) => r.from <= nowDay).toList();
    final effective = h.events.isEmpty ? h.start : h.last(nowDay) + 1;
    if (h.events.isEmpty) {
      rules.clear();
    }
    if (rules.isEmpty ||
        rules.last.goal != goal ||
        rules.last.period != period) {
      rules.add((from: effective, goal: goal, period: period));
    }
    await patch(h, {
      'name': name,
      'goal': goal,
      'rules': encodeRules(rules),
      'extras': jsonEncode(extras),
    });
  }

  Future<void> order(List<Habit> list) async {
    final batch = db.batch();
    for (var i = 0; i < list.length; i++) {
      batch.update(
        'habit',
        {'rank': i, 'changed': stamp},
        where: 'id=?',
        whereArgs: [list[i].id],
      );
    }
    await batch.commit(noResult: true);
  }

  Future<void> duplicate(Habit h) async => db.transaction((tx) async {
    final row = (await tx.query(
      'habit',
      where: 'id=?',
      whereArgs: [h.id],
    )).single;
    final id = await tx.insert('habit', {
      ...row,
      'id': null,
      'uuid': uid(),
      'name': '${String.fromCharCodes(h.name.runes.take(26))} · копия',
      'rank': -stamp,
      'changed': stamp,
      'alarm': '',
    });
    for (final e in h.events) {
      await tx.insert('log', {
        ...e,
        'id': uid(),
        'habit': id,
        'changed': stamp,
      });
    }
  });
  Future<void> removeHabit(Habit h) async => db.transaction((tx) async {
    await tx.delete('log', where: 'habit=?', whereArgs: [h.id]);
    await tx.update(
      'habit',
      {'name': 'Удалено', 'alarm': '', 'removed': 1, 'changed': stamp},
      where: 'id=?',
      whereArgs: [h.id],
    );
  });
  Future<void> modify(RowData e, String? note, int? minute) async {
    await db.update(
      'log',
      {
        'note': note ?? '',
        'minute': minute,
        'removed': note == null ? 1 : 0,
        'changed': stamp,
      },
      where: 'id=?',
      whereArgs: [e['id']],
    );
  }

  Future<int> range(Habit h, int from, int to, int minute, String note) async {
    if (from < h.start || to > nowDay || from > to) throw RangeError('Даты');
    return db.transaction((tx) async {
      final totals = <int, int>{};
      var n = 0;
      for (var d = from; d <= to; d++) {
        final first = h.first(d);
        totals[first] ??= Sqflite.firstIntValue(
          await tx.rawQuery(
            'SELECT COUNT(*) FROM log WHERE habit=? AND day BETWEEN ? AND ? AND removed=0',
            [h.id, first, h.last(d)],
          ),
        )!;
        if (totals[first]! >= h.rule(d).goal) continue;
        await tx.insert('log', event(h.id, d, minute: minute, note: note));
        totals[first] = totals[first]! + 1;
        n++;
      }
      return n;
    });
  }

  Future<void> restoreEvents(Habit h, int d, int expected) async {
    final first = h.first(d), last = h.last(d);
    await db.transaction((tx) async {
      final rows = await tx.query(
        'log',
        where: 'habit=? AND day BETWEEN ? AND ? AND removed=0',
        whereArgs: [h.id, first, last],
      );
      if (rows.length != expected) throw StateError('Данные изменились');
      for (final row in rows) {
        await tx.update(
          'log',
          {'removed': 1, 'note': '', 'changed': stamp},
          where: 'id=?',
          whereArgs: [row['id']],
        );
      }
      for (final e in h.events.where(
        (e) => (e['day'] as int) >= first && (e['day'] as int) <= last,
      )) {
        await tx.insert('log', {
          ...e,
          'changed': stamp,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }

  Future<String> backup() async => db.transaction((tx) async {
    final habits = await tx.query('habit');
    final keys = {for (final h in habits) h['id']: h['uuid']};
    return jsonEncode({
      'ritm': 1,
      'habits': habits,
      'events': [
        for (final e in await tx.query('log'))
          {...e, 'habit': keys[e['habit']]},
      ],
    });
  });
  Future<void> merge(Snapshot snapshot) async => db.transaction((tx) async {
    final ids = <String, int>{};
    for (final r in snapshot.habits) {
      final uuid = r['uuid'] as String;
      final existing = await tx.query(
        'habit',
        where: 'uuid=?',
        whereArgs: [uuid],
      );
      final row = Map<String, Object?>.of(r)..remove('id');
      if (existing.isEmpty) {
        ids[uuid] = await tx.insert('habit', row);
      } else {
        ids[uuid] = existing.single['id'] as int;
        if ((row['changed'] as int) > (existing.single['changed'] as int)) {
          await tx.update('habit', row, where: 'uuid=?', whereArgs: [uuid]);
        }
      }
    }
    for (final e in snapshot.events) {
      final row = {...e, 'habit': ids[e['habit']]};
      final old = await tx.query('log', where: 'id=?', whereArgs: [e['id']]);
      if (old.isEmpty) {
        await tx.insert('log', row);
      } else if ((e['changed'] as int) > (old.single['changed'] as int)) {
        if (old.single['habit'] != row['habit']) throw const FormatException();
        await tx.update('log', row, where: 'id=?', whereArgs: [e['id']]);
      }
    }
    await tx.execute(
      'DELETE FROM log WHERE habit IN (SELECT id FROM habit WHERE removed=1)',
    );
  });
}

class Snapshot {
  final List<RowData> habits, events;
  Snapshot(this.habits, this.events);
  factory Snapshot.parse(String input) {
    final data = jsonDecode(input);
    void check(bool valid) {
      if (!valid) throw const FormatException('Неверный формат Dotwave');
    }

    check(data is Map && data['ritm'] == 1);
    final habits = (data['habits'] as List).cast<RowData>(),
        events = (data['events'] as List).cast<RowData>();
    final starts = <String, int>{};
    final ids = <String>{};
    bool key(Object? id) =>
        id is String && RegExp(r'^[a-f0-9]{32}$').hasMatch(id);
    bool valid(RowData r, String fields) =>
        r.length == fields.split(' ').length &&
        fields.split(' ').every(r.containsKey) &&
        r['changed'] is int &&
        [0, 1].contains(r['removed']);
    for (final r in habits) {
      check(
        valid(
          r,
          'id name goal start icon color uuid rules alarm archived rank changed removed${r.containsKey('extras') ? ' extras' : ''}',
        ),
      );
      final id = r['uuid'] as String, start = r['start'] as int;
      check(
        key(id) &&
            !starts.containsKey(id) &&
            start >= 0 &&
            start <= nowDay + 1 &&
            r['rank'] is int &&
            r['color'] is int &&
            r['goal'] is int &&
            [0, 1].contains(r['archived']),
      );
      check(
        (r['name'] as String).trim().isNotEmpty &&
            (r['name'] as String).length <= 256 &&
            (r['icon'] as String).length <= 32,
      );
      if (r.containsKey('extras')) decodeExtras(r['extras'] as String);
      final alarm = r['alarm'] as String;
      check(
        alarm.isEmpty ||
            RegExp(r'^(?:[0-9]{1,3}|1[0-3][0-9]{2}|14[0-3][0-9]):[1-7]{1,7}$')
                .hasMatch(alarm),
      );
      starts[id] = start;
      final rules = decodeRules(r['rules'] as String);
      check(rules.isNotEmpty && rules.first.from == start);
      int prev = start - 1;
      for (final rule in rules) {
        check(
          rule.goal > 0 &&
              rule.goal <= 999 &&
              rule.period >= 0 &&
              rule.period <= 2 &&
              rule.from > prev &&
              rule.from <= nowDay + 33,
        );
        prev = rule.from;
      }
    }
    for (final r in events) {
      check(valid(r, 'id habit day minute note changed removed'));
      final d = r['day'] as int, m = r['minute'] as int?;
      check(
        key(r['id']) &&
            ids.add(r['id'] as String) &&
            starts.containsKey(r['habit']) &&
            d >= starts[r['habit']]! &&
            d <= nowDay + 1 &&
            (m == null || m >= 0 && m < 1440) &&
            (r['note'] as String).length <= 10000,
      );
    }
    return Snapshot(habits, events);
  }
}
