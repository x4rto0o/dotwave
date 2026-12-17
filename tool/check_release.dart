import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart' show getDatabasesPath;
import 'package:ritm/store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!(await getDatabasesPath()).contains('/dev.ritm.releasecheck/')) {
    throw StateError('Requires an isolated releasecheck build');
  }
  final store = await Store.open();
  final habits = await store.read();
  if (habits.isEmpty) {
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
  runApp(const MaterialApp(home: Scaffold(body: Center(child: Text('OK')))));
}
