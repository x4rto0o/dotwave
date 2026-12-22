import 'package:flutter/widgets.dart';
import 'package:sqflite/sqflite.dart' show getDatabasesPath;
import 'package:ritm/main.dart' as app;
import 'package:ritm/store.dart';
import 'package:ritm/today.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!(await getDatabasesPath()).contains('/dev.ritm.motionqa/')) {
    throw StateError('Test package required');
  }
  final session = await widgets.invokeMapMethod<String, dynamic>('session');
  final db = await Store.open(path: session!['db']);
  if ((await db.read()).isEmpty && session['name'] == null) {
    for (int i = 29; i >= 0; i--) {
      await db.add(
        ['Прогулка', 'Чтение', 'Вода', 'Йога', 'Рисование', 'Сон'][i % 6] +
            (i < 6 ? '' : ' · $i'),
        i == 1
            ? 3
            : i == 2
            ? 8
            : 1,
        period: i == 1 ? 1 : 0,
        icon: ['🚶', '📚', '💧', '🧘', '🎨', '🌙'][i % 6],
        color: palette.keys.elementAt([6, 3, 2, 4, 0, 9][i % 6]),
        start: nowDay - 150,
      );
    }
    final b = db.db.batch();
    for (final h in await db.read()) {
      for (int i = 1; i <= 150; i++) {
        if ((i * 31 + h.id * 17) % 13 < 8 && (h.period == 0 || i % 3 == 0)) {
          b.insert('log', event(h.id, nowDay - i));
        }
      }
    }
    await b.commit(noResult: true);
  }
  WidgetsBinding.instance.addTimingsCallback((frames) {
    for (final f in frames) {
      debugPrint(
        'DW_FRAME ${f.buildDuration.inMicroseconds} ${f.rasterDuration.inMicroseconds}',
      );
    }
  });
  await app.loadProfile();
}
