part of 'today.dart';

extension _Views on _TodayState {
  void openHabit(Habit h) => paint(() {
    details = h.id;
    historyPage = 0;
    month = boundary(today, 2);
  });

  Widget switchViews() {
    final colors = Theme.of(context).colorScheme;
    const modes = [
      (Icons.view_agenda_outlined, Icons.view_agenda_rounded, 'Карточки'),
      (Icons.checklist_rounded, Icons.fact_check_rounded, 'Последние 5 дней'),
      (Icons.calendar_month_outlined, Icons.calendar_month_rounded, 'За месяц'),
    ];
    void select(int i) => paint(() => viewMode = i);
    return Material(
      key: const ValueKey('iosDock'),
      type: MaterialType.card,
      elevation: 6,
      shadowColor: Colors.black45,
      shape: const StadiumBorder(),
      color: Colors.transparent,
      clipBehavior: Clip.antiAlias,
      child: _Sheen(
        radius: 100,
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: colors.surfaceContainerHigh.withValues(alpha: .88),
              shape: StadiumBorder(
                side: BorderSide(
                  color: colors.onSurface.withValues(alpha: .12),
                ),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(5),
              child: SizedBox(
                width: 192,
                height: 48,
                child: Stack(
                  children: [
                    AnimatedAlign(
                      alignment: Alignment(viewMode - 1.0, 0),
                      curve: Curves.easeOutQuart,
                      duration: _motionTime(context, 335),
                      child: _Sheen(
                        radius: 100,
                        child: DecoratedBox(
                          key: const ValueKey('activeView'),
                          decoration: ShapeDecoration(
                            color: colors.surfaceContainerHighest,
                            shape: const StadiumBorder(),
                          ),
                          child: const SizedBox(width: 64, height: 48),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        for (int i = 0; i < modes.length; i++)
                          Expanded(
                            child: Semantics(
                              selected: viewMode == i,
                              child: _Press(
                                factor: .90,
                                child: IconButton(
                                  tooltip: modes[i].$3,
                                  onPressed: () => select(i),
                                  style: IconButton.styleFrom(
                                    minimumSize: const Size(64, 48),
                                    foregroundColor: viewMode == i
                                        ? colors.primary
                                        : colors.onSurfaceVariant,
                                    shape: const StadiumBorder(),
                                  ),
                                  icon: AnimatedScale(
                                    scale: viewMode == i ? 1.06 : .93,
                                    curve: Curves.easeOutBack,
                                    duration: _motionTime(context, 290),
                                    child: _Swap(
                                      viewMode == i,
                                      Icon(
                                        viewMode == i
                                            ? modes[i].$2
                                            : modes[i].$1,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget fiveDays(List<Habit> list) => Card(
    child: Padding(
      padding: const EdgeInsets.all(10),
      child: Column(
        children: [
          Row(
            children: [
              const Expanded(flex: 4, child: Text('За 5 дней')),
              for (int d = today - 4; d <= today; d++)
                Expanded(
                  child: Text(
                    '${weekdays[dateOf(d).weekday - 1]}\n${dateOf(d).day}',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ),
            ],
          ),
          const Divider(),
          for (final h in list)
            Row(
              children: [
                Expanded(
                  flex: 4,
                  child: InkWell(
                    onTap: () => openHabit(h),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: habitLabel(h),
                    ),
                  ),
                ),
                for (int d = today - 4; d <= today; d++) dayBox(h, d),
              ],
            ),
        ],
      ),
    ),
  );

  Widget dayBox(Habit h, int d, {bool numbered = false, bool mini = false}) {
    final scheme = Theme.of(context).colorScheme, tone = habitAccent(h, scheme);
    final enabled = d >= h.start && d <= today;
    final amount = h.history[d] ?? 0;
    final done = amount > 0;
    return Expanded(
      child: Padding(
        padding: EdgeInsets.all(mini ? 1.3 : 2),
        child: AspectRatio(
          aspectRatio: 1,
          child: Material(
            color: Color.lerp(
              scheme.surfaceContainer,
              tone,
              done
                  ? 1
                  : enabled
                  ? 0.18
                  : mini
                  ? .13
                  : 0.05,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(100),
              side: d == today
                  ? BorderSide(color: tone, width: 1.5)
                  : BorderSide.none,
            ),
            child: InkWell(
              onTap: mini
                  ? () => openHabit(h)
                  : enabled
                  ? () => edit(h, d)
                  : null,
              onLongPress: enabled && !mini ? () => dayNote(h, d) : null,
              child: Center(
                child: numbered
                    ? Text(
                        '${dateOf(d).day}${h.extras.containsKey("note$d") ? "·" : ""}',
                        style: TextStyle(
                          color: done
                              ? contrastInk(tone)
                              : enabled
                              ? scheme.onSurface
                              : scheme.outline,
                        ),
                      )
                    : done && !mini
                    ? FittedBox(
                        child: Text(
                          '$amount',
                          style: TextStyle(color: contrastInk(tone)),
                        ),
                      )
                    : null,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget calendar(Habit h, int m, {bool mini = false}) {
    final first = boundary(m, 1), end = boundary(m, 2, 1);
    return Column(
      children: [
        if (!mini)
          Row(
            children: [
              for (final w in weekdays) Expanded(child: Center(child: Text(w))),
            ],
          ),
        for (int r = 0; r < (mini ? 6 : ((end - first) / 7).ceil()); r++)
          Row(
            children: [
              for (int d = first + r * 7; d < first + r * 7 + 7; d++)
                if (mini && (d < m || d >= end))
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(1.3),
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.onSurface
                                .withValues(alpha: .045),
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    ),
                  )
                else if (d < m || d >= end)
                  const Expanded(child: AspectRatio(aspectRatio: 1))
                else
                  dayBox(h, d, mini: mini, numbered: !mini),
            ],
          ),
      ],
    );
  }

  Widget monthsView(List<Habit> list) {
    final m = overviewMonth ?? boundary(today, 2);
    return Column(
      children: [
        Row(
          children: [
            IconButton(
              onPressed: list.any((h) => h.start < m)
                  ? () => paint(() => overviewMonth = boundary(m, 2, -1))
                  : null,
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: TextButton(
                onPressed: () => paint(() => overviewMonth = null),
                child: Text(monthTitle(m)),
              ),
            ),
            IconButton(
              onPressed: m < boundary(today, 2)
                  ? () => paint(() => overviewMonth = boundary(m, 2, 1))
                  : null,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        LayoutBuilder(
          builder: (_, box) => SizedBox(
            width: box.maxWidth,
            child: Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final h in list)
                  SizedBox.square(
                    dimension: (box.maxWidth - 10) / 2,
                    child: Card(
                      margin: EdgeInsets.zero,
                      clipBehavior: Clip.antiAlias,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: _Sheen(
                        radius: 20,
                        tint: Color(h.color),
                        child: InkWell(
                          onTap: () => openHabit(h),
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: Column(
                              children: [
                                Expanded(
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: habitLabel(
                                      h,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall,
                                    ),
                                  ),
                                ),
                                calendar(h, m, mini: true),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> dayNote(Habit h, int d) async {
    final key = 'note$d';
    var note = h.extras[key] ?? '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Заметка · ${full(d)}'),
        content: TextFormField(
          initialValue: note,
          autofocus: true,
          maxLength: 1000,
          maxLines: 4,
          onChanged: (v) => note = v.trim(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Назад'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Сохранить'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final extras = {...h.extras, key: note};
    if (note.isEmpty) extras.remove(key);
    await update(() => db.patch(h, {'extras': jsonEncode(extras)}));
  }
}

class _Sheen extends StatelessWidget {
  const _Sheen({required this.child, required this.radius, this.tint});
  final Widget child;
  final double radius;
  final Color? tint;
  @override
  Widget build(BuildContext context) => CustomPaint(
    foregroundPainter: _Highlight(
      radius,
      Theme.of(context).brightness == Brightness.dark,
      tint,
    ),
    child: child,
  );
}

class _Highlight extends CustomPainter {
  const _Highlight(this.radius, this.dark, this.tint);
  final Color? tint;
  final double radius;
  final bool dark;
  @override
  void paint(Canvas canvas, Size size) {
    if (size.shortestSide < 2) return;
    final bounds = Offset.zero & size;
    final outline = RRect.fromRectAndRadius(
      bounds.deflate(.55),
      Radius.circular(radius),
    );
    final color = tint == null
        ? (dark ? Colors.white : Colors.black)
        : Color.lerp(
            tint,
            dark ? Colors.white : Colors.black,
            dark ? 0.28 : .06,
          )!;
    final strength = tint == null ? 0.20 : .58;
    final edge = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        color.withValues(alpha: strength),
        color.withValues(alpha: strength * .08),
        color.withValues(alpha: strength * .04),
        color.withValues(alpha: strength * .65),
      ],
      stops: const [0, .38, .66, 1],
    );
    canvas.drawRRect(
      outline,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .85
        ..shader = edge.createShader(bounds),
    );
  }

  @override
  bool shouldRepaint(_Highlight old) =>
      radius != old.radius || dark != old.dark || tint != old.tint;
}
