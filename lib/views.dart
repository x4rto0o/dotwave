part of 'today.dart';

extension _Views on _TodayState {
  void openHabit(Habit h) => paint(() {
    details = h.id;
    historyPage = 0;
    month = boundary(today, 2);
  });

  Widget switchViews({int? sample, ValueChanged<int>? choose}) {
    final index = sample ?? viewMode;
    final colors = Theme.of(context).colorScheme;
    const modes = [
      (
        Icons.view_agenda_outlined,
        Icons.view_agenda_rounded,
        'Карточки',
        'Карточки',
      ),
      (
        Icons.checklist_rounded,
        Icons.fact_check_rounded,
        'Последние 5 дней',
        '5 дней',
      ),
      (
        Icons.calendar_month_outlined,
        Icons.calendar_month_rounded,
        'За месяц',
        'Месяц',
      ),
    ];
    final width = math.min(412.0, MediaQuery.sizeOf(context).width - 40);
    final font = MediaQuery.textScalerOf(context).scale(13);
    final height = 36 + font * 1.6;
    final long = font * 9 < width / 3;
    return Material(
      key: const ValueKey('iosDock'),
      type: MaterialType.card,
      elevation: 4,
      shadowColor: Colors.black38,
      color: colors.surfaceContainerHighest,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: SizedBox(
          width: width,
          height: height,
          child: LayoutBuilder(
            builder: (_, box) => Stack(
              children: [
                _Physics(
                  index.toDouble(),
                  (v, speed, child) => Transform.translate(
                    offset: Offset(v * box.maxWidth / 3, 0),
                    child: Transform.scale(
                      scaleX: 1 + math.min(.035, speed.abs() * .003),
                      child: child,
                    ),
                  ),
                  kind: _Spring.slide,
                  child: Container(
                    key: const ValueKey('activeView'),
                    width: box.maxWidth / 3,
                    height: height,
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(64),
                      boxShadow: const [
                        BoxShadow(
                          color: Colors.black12,
                          blurRadius: 5,
                          offset: Offset(0, 1),
                        ),
                      ],
                    ),
                  ),
                ),
                Row(
                  children: [
                    for (int i = 0; i < 3; i++)
                      Expanded(
                        child: Tooltip(
                          message: modes[i].$3,
                          child: Semantics(
                            selected: index == i,
                            button: true,
                            child: _Press(
                              child: InkWell(
                                customBorder: const StadiumBorder(),
                                onTap: () {
                                  if (choose != null) {
                                    choose(i);
                                    return;
                                  }
                                  if (viewMode == i) return;
                                  paint(() => viewMode = i);
                                  if (prefs['startMode'] == 'last') {
                                    unawaited(pref('lastMode', '$i'));
                                  }
                                },
                                child: ExcludeSemantics(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      _Physics(
                                        index == i ? 1.06 : .93,
                                        (s, _, child) => Transform.scale(
                                          scale: s,
                                          child: child,
                                        ),
                                        child: Icon(
                                          index == i
                                              ? modes[i].$2
                                              : modes[i].$1,
                                          color: index == i
                                              ? colors.primary
                                              : colors.onSurfaceVariant,
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 4,
                                        ),
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            long ? modes[i].$3 : modes[i].$4,
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: index == i
                                                  ? FontWeight.bold
                                                  : FontWeight.normal,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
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
                    ? FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '${dateOf(d).day}${h.extras.containsKey("note$d") ? "·" : ""}',
                          style: TextStyle(
                            color: done
                                ? contrastInk(tone)
                                : enabled
                                ? scheme.onSurface
                                : scheme.outline,
                          ),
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
                    dimension: MediaQuery.textScalerOf(context).scale(16) > 20
                        ? box.maxWidth
                        : (box.maxWidth - 10) / 2,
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

// A single canvas for the static history keeps scrolling independent of cell count.
class HomeMatrix extends StatelessWidget {
  const HomeMatrix({
    super.key,
    required this.days,
    required this.habit,
    required this.today,
    required this.onOpen,
    required this.pulse,
    required this.tone,
    required this.square,
    required this.large,
  });
  final List<int> days;
  final Habit habit;
  final int today, pulse;
  final ValueChanged<int> onOpen;
  final Color tone;
  final bool square, large;
  @override
  Widget build(BuildContext context) {
    final cols = days.length ~/ 7;
    final live = days.indexOf(today);
    final painter = _HistoryPaint(
      this,
      Theme.of(context).colorScheme.surfaceContainerLow,
    );
    return LayoutBuilder(
      builder: (_, box) {
        final pitch = box.maxWidth / cols;
        return GestureDetector(
          excludeFromSemantics: true,
          behavior: HitTestBehavior.opaque,
          onTapUp: (details) {
            final x = (details.localPosition.dx / pitch).floor().clamp(
              0,
              cols - 1,
            );
            final y = (details.localPosition.dy / pitch).floor().clamp(0, 6);
            final day = days[x * 7 + y];
            if (day >= habit.start && day <= today) onOpen(day);
          },
          child: RepaintBoundary(
            child: CustomPaint(
              painter: painter,
              child: SizedBox(
                width: box.maxWidth,
                height: 7 * pitch,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    if (live >= 0)
                      Positioned(
                        left: (live ~/ 7) * pitch,
                        top: (live % 7) * pitch,
                        width: pitch,
                        height: pitch,
                        child: _LiveDot(
                          key: ValueKey((habit.id, today)),
                          value: pulse,
                          child: CustomPaint(
                            painter: _HistoryPaint(
                              this,
                              painter.surface,
                              current: true,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _HistoryPaint extends CustomPainter {
  _HistoryPaint(this.grid, this.surface, {this.current = false});
  final HomeMatrix grid;
  final Color surface;
  final bool current;
  @override
  void paint(Canvas canvas, Size size) {
    final pitch = current ? size.width : size.height / 7;
    final r = math.max(.5, pitch / 2 - (grid.large ? .48 : 1));
    final paint = Paint()..strokeWidth = 1;
    for (int i = 0; i < grid.days.length; i++) {
      final d = grid.days[i];
      if ((d == grid.today) != current) continue;
      final h = grid.habit;
      final active = d >= h.start && d <= grid.today;
      final value = active ? h.count(d) : 0;
      final ratio = (value / h.rule(d).goal).clamp(0.0, 1.0);
      final center = current
          ? size.center(Offset.zero)
          : Offset((i ~/ 7 + .5) * pitch, (i % 7 + .5) * pitch);
      final rect = RRect.fromRectAndRadius(
        Rect.fromCircle(center: center, radius: r),
        Radius.circular(grid.square ? r * .45 : r),
      );
      paint.style = PaintingStyle.fill;
      paint.color = active
          ? Color.lerp(surface, grid.tone, .28 + .72 * ratio)!
          : grid.tone.withValues(alpha: .2);
      canvas.drawRRect(rect, paint);
      if (ratio > 0 && ratio < 1) {
        paint.color = surface;
        canvas.drawRect(
          Rect.fromCenter(center: center, width: r * 1.35, height: 1.6),
          paint,
        );
      }
      if (current) {
        paint.style = PaintingStyle.stroke;
        paint.color = grid.tone;
        canvas.drawRRect(rect.deflate(.45), paint);
      }
    }
  }

  @override
  SemanticsBuilderCallback? get semanticsBuilder => current
      ? null
      : (size) {
          final pitch = size.height / 7;
          final h = grid.habit;
          return [
            for (final (i, d) in grid.days.indexed)
              if (d >= h.start && d <= grid.today)
                CustomPainterSemantics(
                  rect: Rect.fromLTWH(
                    i ~/ 7 * pitch,
                    i % 7 * pitch,
                    pitch,
                    pitch,
                  ),
                  properties: SemanticsProperties(
                    label: '${label(d)}, ${h.count(d)} из ${h.rule(d).goal}',
                    textDirection: TextDirection.ltr,
                    button: true,
                    onTap: () => grid.onOpen(d),
                  ),
                ),
          ];
        };
  @override
  bool shouldRepaint(_HistoryPaint old) =>
      grid != old.grid || surface != old.surface;
}
