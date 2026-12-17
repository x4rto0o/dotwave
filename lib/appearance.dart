part of 'today.dart';

class AppearancePage extends StatelessWidget {
  const AppearancePage({super.key, required this.save});
  final Future<void> Function(String, String) save;

  Future<void> apply(BuildContext context, String key, String value) async {
    try {
      await save(key, value);
      appearance.value = {...appearance.value, key: value};
      if (key == 'theme' || key == 'amoled') unawaited(refreshWidgets());
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Не удалось сохранить тему')),
        );
      }
    }
  }

  @override
  Widget build(
    BuildContext context,
  ) => ValueListenableBuilder<Map<String, String>>(
    valueListenable: appearance,
    builder: (ctx, prefs, _) {
      final colors = Theme.of(ctx).colorScheme;
      final mode = prefs['theme'] ?? 'system';
      final accent = prefs['accent'] ?? '';
      const swatches = [
        '008577',
        '007AFF',
        '6355D8',
        'AB47BC',
        'E34A78',
        'EA5825',
        'C79A12',
        '409653',
      ];
      Widget heading(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(6, 4, 0, 10),
        child: Text(
          text,
          style: Theme.of(ctx).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w600),
        ),
      );
      return Scaffold(
        appBar: AppBar(title: const Text('Оформление')),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              heading('Режим'),
              Card(
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(10),
                      child: Wrap(
                        spacing: 6,
                        children: [
                          for (final m in ThemeMode.values)
                            ChoiceChip(
                              showCheckmark: false,
                              label: Text(
                                ['Система', 'Светлая', 'Тёмная'][m.index],
                              ),
                              selected: mode == m.name,
                              onSelected: (_) => apply(ctx, 'theme', m.name),
                            ),
                        ],
                      ),
                    ),
                    const Divider(height: 1),
                    const Padding(
                      padding: EdgeInsets.only(top: 12),
                      child: Text('Палитра тёмной темы'),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 4, 8, 12),
                      child: Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 6,
                        children: [
                          for (final black in [false, true])
                            ChoiceChip(
                              showCheckmark: false,
                              avatar: Container(
                                width: 18,
                                height: 18,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: black
                                      ? Colors.black
                                      : const Color(0xff1c1c20),
                                  border: Border.all(color: colors.outline),
                                ),
                              ),
                              label: Text(black ? 'AMOLED' : 'По умолчанию'),
                              selected: (prefs['amoled'] == '1') == black,
                              onSelected: (_) =>
                                  apply(ctx, 'amoled', black ? '1' : '0'),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              heading('Акцентный цвет'),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: Icon(Icons.auto_awesome, color: colors.primary),
                      title: const Text('Синий iOS'),
                      trailing: accent.isEmpty
                          ? Icon(Icons.check, color: colors.primary)
                          : null,
                      onTap: () => apply(ctx, 'accent', ''),
                    ),
                    Wrap(
                      alignment: WrapAlignment.center,
                      children: [
                        for (final hex in swatches)
                          IconButton(
                            tooltip: '#$hex',
                            onPressed: () => apply(ctx, 'accent', hex),
                            icon: CircleAvatar(
                              radius: 17,
                              backgroundColor: Color(
                                0xff000000 | int.parse(hex, radix: 16),
                              ),
                              child: accent == hex
                                  ? const Icon(Icons.check, color: Colors.white)
                                  : null,
                            ),
                          ),
                      ],
                    ),
                    ListTile(
                      leading: Icon(Icons.colorize, color: colors.primary),
                      title: const Text('Свой цвет'),
                      subtitle: accent.isEmpty ? null : Text('#$accent'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () async {
                        final result = await showDialog<String>(
                          context: ctx,
                          builder: (_) => _ColorPicker(
                            initial: accent.isEmpty
                                ? colors.primary.toARGB32() & 0xffffff
                                : int.parse(accent, radix: 16),
                          ),
                        );
                        if (result != null && ctx.mounted) {
                          await apply(ctx, 'accent', result);
                        }
                      },
                    ),
                  ],
                ),
              ),
              const Text(
                'Цвета привычек сохраняются. Оттенки интерфейса подстраиваются под контраст темы.',
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _ColorPicker extends StatefulWidget {
  const _ColorPicker({required this.initial});
  final int initial;
  @override
  State<_ColorPicker> createState() => _ColorPickerState();
}

class _ColorPickerState extends State<_ColorPicker> {
  late int rgb = widget.initial;
  String get hex => rgb.toRadixString(16).padLeft(6, '0').toUpperCase();
  late final field = TextEditingController(text: hex);
  bool valid = true;
  @override
  void dispose() {
    field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('Свой цвет'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          height: 52,
          decoration: BoxDecoration(
            color: Color(0xff000000 | rgb),
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: field,
          decoration: InputDecoration(
            labelText: 'HEX',
            prefixText: '#',
            errorText: valid ? null : 'Введите 6 символов',
          ),
          onChanged: (v) => setState(() {
            final value = v.trim().replaceFirst(RegExp(r'^#'), '');
            valid = RegExp(r'^[a-fA-F0-9]{6}$').hasMatch(value);
            if (valid) rgb = int.parse(value, radix: 16);
          }),
        ),
        for (int i = 0; i < 3; i++)
          Row(
            children: [
              Text('RGB'[i]),
              Expanded(
                child: Slider(
                  min: 0,
                  max: 255,
                  divisions: 255,
                  value: ((rgb >> (16 - i * 8)) & 255).toDouble(),
                  onChanged: (v) => setState(() {
                    final shift = 16 - i * 8;
                    rgb = (rgb & ~(255 << shift)) | (v.round() << shift);
                    field.text = hex;
                    valid = true;
                  }),
                ),
              ),
            ],
          ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Отмена'),
      ),
      FilledButton(
        onPressed: valid ? () => Navigator.pop(context, hex) : null,
        child: const Text('Применить'),
      ),
    ],
  );
}
