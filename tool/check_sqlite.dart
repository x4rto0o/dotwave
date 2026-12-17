import 'package:material_ui/material_ui.dart';
import 'package:ritm/store.dart';

// Install this entry point twice (cold start) to verify Android persistence.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await Store.open(path: 'ritm_smoke_v1.db');
  final before = await store.read();
  final day = dayOf(DateTime.now());
  String status;
  if (before.isEmpty) {
    await store.add('Проверка', 4);
    final habit = (await store.read()).single;
    await store.set(habit, day, 3);
    status = 'Записано 3 из 4';
  } else {
    final habit = before.single;
    if (habit.count(habit.start) != 3) throw StateError('Expected 3');
    await store.set(habit, habit.start, 4);
    if ((await store.read()).single.streak(habit.start) != 1) {
      throw StateError('Expected one completed day');
    }
    await store.set(habit, habit.start, 3);
    status = 'После перезапуска 3 из 4';
  }
  await store.db.close();
  debugPrint('RITM_SQLITE $status');
  runApp(
    MaterialApp(
      home: Scaffold(body: Center(child: Text(status))),
    ),
  );
}
