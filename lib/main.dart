import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoScrollBehavior;
import 'package:material_ui/material_ui.dart';

import 'store.dart';
import 'today.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await loadProfile();
  } catch (e) {
    runApp(
      const MaterialApp(
        home: Scaffold(
          body: Center(child: Text('Не удалось открыть базу Dotwave')),
        ),
      ),
    );
  }
}

Store? current;
Future<void> loadProfile() async {
  final session =
      await widgets.invokeMapMethod<String, dynamic>('session') ?? {};
  final db = await Store.open(path: session['db'] as String);
  final old = current;
  if (old != null && old.db.path != db.db.path) {
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
  }
  current = db;
  final settings = await db.settings();
  appearance.value = settings;
  runApp(
    ValueListenableBuilder<Map<String, String>>(
      valueListenable: appearance,
      builder: (_, options, child) {
        final custom = int.tryParse(options['accent'] ?? '', radix: 16);
        final color = custom != null
            ? Color(0xff000000 | custom)
            : const Color(0xff007aff);
        return MaterialApp(
          key: ValueKey((session['db'], session['name'])),
          title: 'Dotwave',
          scrollBehavior: const CupertinoScrollBehavior(),
          supportedLocales: const [Locale('ru')],
          locale: const Locale('ru'),
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          debugShowCheckedModeBanner: false,
          themeMode: ThemeMode.values.byName(options['theme'] ?? 'system'),
          theme: design(Brightness.light, color),
          darkTheme: design(Brightness.dark, color, options['amoled'] == '1'),
          home: Today(db, session: session, reload: loadProfile),
        );
      },
    ),
  );
  if (old != null && old.db != db.db) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      old.db.close();
    });
  }
}

ThemeData design(
  Brightness brightness, [
  Color seed = const Color(0xff007aff),
  bool amoled = false,
]) {
  final dark = brightness == Brightness.dark;
  var scheme = ColorScheme.fromSeed(
    seedColor: seed,
    brightness: brightness,
    dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
  );

  Color surface(int light, int graphite, int black) => Color(
    !dark
        ? light
        : amoled
        ? black
        : graphite,
  );
  final background = surface(0xfff2f2f7, 0xff101012, 0xff000000);
  final panel = surface(0xffffffff, 0xff1c1c1e, 0xff101012);
  final raised = surface(0xffe5e5ea, 0xff414147, 0xff232326);
  scheme = scheme.copyWith(
    surface: background,
    surfaceDim: background,
    surfaceBright: raised,
    surfaceContainerLowest: background,
    surfaceContainerLow: surface(0xffffffff, 0xff18181b, 0xff0a0a0b),
    surfaceContainer: panel,
    surfaceContainerHigh: surface(0xffffffff, 0xff35353a, 0xff19191c),
    surfaceContainerHighest: raised,
    secondaryContainer: raised,
    onSecondaryContainer: scheme.primary,
    onSurface: dark ? const Color(0xfff5f5f7) : const Color(0xff1c1c1e),
    onSurfaceVariant: surface(0xff49494f, 0xffd0d0d5, 0xffc7c7cc),
    outlineVariant: surface(0xffd1d1d6, 0xff515157, 0xff303035),
    surfaceTint: Colors.transparent,
  );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(20));
  return ThemeData(
    textTheme: const TextTheme(
      bodyLarge: TextStyle(fontSize: 17),
      bodyMedium: TextStyle(
        fontSize: 16,
        fontFeatures: [FontFeature.tabularFigures()],
      ),
      bodySmall: TextStyle(fontSize: 13),
    ),
    useMaterial3: true,
    platform: TargetPlatform.iOS,
    splashFactory: NoSplash.splashFactory,
    visualDensity: VisualDensity.standard,
    dialogTheme: DialogThemeData(
      shape: shape,
      backgroundColor: scheme.surfaceContainerHigh,
    ),
    listTileTheme: ListTileThemeData(iconColor: scheme.primary),
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    canvasColor: background,
    dividerColor: scheme.outlineVariant,
    cardColor: panel,
    appBarTheme: AppBarThemeData(
      backgroundColor: scheme.surface,
      centerTitle: true,
      titleTextStyle: TextStyle(
        color: scheme.onSurface,
        fontSize: 18,
        fontWeight: FontWeight.w500,
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: scheme.surfaceContainerHigh,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: scheme.surfaceContainerLow,
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: scheme.surfaceContainerHighest,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide.none,
      ),
    ),
    cardTheme: CardThemeData(
      color: scheme.surfaceContainer,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: shape,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
  );
}
