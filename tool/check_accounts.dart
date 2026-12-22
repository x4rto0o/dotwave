import 'package:flutter/services.dart';
import 'package:sqflite/sqflite.dart' show getDatabasesPath;
import 'package:material_ui/material_ui.dart';
import 'package:ritm/store.dart';
import 'package:ritm/today.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Future<Map<String, dynamic>> session() async =>
      (await widgets.invokeMapMethod<String, dynamic>('session'))!;
  void check(bool valid) {
    if (!valid) {
      throw StateError('Unexpected profile state');
    }
  }

  final args = {'name': 'Test-${uid().substring(0, 8)}', 'password': uid()};
  try {
    final guest = await session();
    check(
      (await getDatabasesPath()).contains('/dev.ritm.accountcheck/') &&
          guest['name'] == null,
    );
    final store = await Store.open(path: guest['db']);
    await store.add('Test', 1, icon: vectorKey(Icons.directions_run_outlined));
    final h = (await store.read()).single;
    await store.set(h, nowDay, 1);
    final profile =
        (LocalProfile()
              ..name = 'Demo only'
              ..focus = 'Private focus'
              ..hidden = ['awards'])
            .encode();
    await store.preference(LocalProfile.key, profile);
    check(!(await store.backup()).contains('Private focus'));
    await store.db.close();
    await widgets.invokeMethod('register', args);
    check((await session())['name'] == args['name']);
    await widgets.invokeMethod('logout');
    final fresh = await session();
    check(fresh['db'] != guest['db'] && fresh['name'] == null);
    final other = await Store.open(path: fresh['db']);
    check(
      (await other.read()).isEmpty &&
          !(await other.settings()).containsKey(LocalProfile.key),
    );
    await other.db.close();
    bool rejected = false;
    try {
      await widgets.invokeMethod('login', {...args, 'password': uid()});
    } on PlatformException {
      rejected = true;
    }
    check(rejected && (await session())['db'] == fresh['db']);
    await widgets.invokeMethod('login', args);
    final restored = await session();
    check(restored['db'] == guest['db']);
    final saved = await Store.open(path: restored['db']);
    check((await saved.settings())[LocalProfile.key] == profile);
    final habits = await saved.read();
    check(
      habits.single.icon == vectorKey(Icons.directions_run_outlined) &&
          Progression(habits, nowDay).xp == 25,
    );
    await saved.db.close();
    await widgets.invokeMethod('logout');
    debugPrint('DOTWAVE_ACCOUNT_CHECK_OK');
    runApp(
      const MaterialApp(
        home: Scaffold(body: Center(child: Text('OK'))),
      ),
    );
  } catch (e) {
    debugPrint('DOTWAVE_ACCOUNT_CHECK_FAILED $e');
    rethrow;
  }
}
