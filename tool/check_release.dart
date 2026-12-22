import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart' show getDatabasesPath, openDatabase;
import 'package:ritm/store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!(await getDatabasesPath()).contains('/dev.ritm.releasecheck/')) {
    throw StateError('Requires an isolated releasecheck build');
  }
  final store = await Store.open();
  final habits = await store.read();
  if (habits.isEmpty) {
    final old = await openDatabase(
      'previous.db',
      version: 1,
      onCreate: (db, _) async {
        await db.execute(
          'CREATE TABLE habit(id INTEGER PRIMARY KEY,name TEXT NOT NULL,goal INTEGER NOT NULL,start INTEGER NOT NULL)',
        );
        await db.execute(
          'CREATE TABLE entry(habit INTEGER,day INTEGER,value INTEGER,PRIMARY KEY(habit,day))',
        );
        await db.insert('habit', {
          'id': 1,
          'name': 'Шаги',
          'goal': 3,
          'start': nowDay - 2,
        });
        await db.insert('entry', {'habit': 1, 'day': nowDay - 1, 'value': 2});
      },
    );
    await old.close();
    final upgraded = await Store.open(path: 'previous.db');
    final sample = (await upgraded.read()).single;
    if (sample.count(nowDay - 1) != 2 ||
        sample.name != 'Шаги' ||
        (await upgraded.settings()).isNotEmpty) {
      throw StateError('Legacy migration failed');
    }
    await upgraded.db.close();
    debugPrint('DOTWAVE_MIGRATION_OK');
    await store.add('Зал', 3, period: 1);
    await store.set((await store.read()).single, nowDay, 1);
    debugPrint('DOTWAVE_WEEK_READY');
  } else {
    final copy = await Store.open(path: 'import.db');
    final snapshot = Snapshot.parse(await store.backup());
    await copy.merge(snapshot);
    await copy.merge(snapshot);
    final h = (await copy.read()).single;
    if (h.period != 1 || h.goal != 3 || h.count(nowDay) != 2) {
      throw StateError('Weekly count or JSON round trip failed');
    }
    await copy.db.close();
    debugPrint('DOTWAVE_RESTART_AND_JSON_OK');
  }
  await store.db.close();
  runApp(
    const MaterialApp(
      home: Scaffold(body: Center(child: Text('OK'))),
    ),
  );
}
