part of 'today.dart';

const _settle = Curves.easeOutCubic;

Duration _motionTime(BuildContext context, int milliseconds) =>
    MediaQuery.disableAnimationsOf(context)
    ? Duration.zero
    : Duration(
        milliseconds: _intensity == 0 ? milliseconds ~/ 2 : milliseconds,
      );

typedef _HabitInput = (
  String,
  int,
  int,
  String,
  int,
  int,
  Map<String, String>,
  String,
);

Future<_HabitInput?> _habitSheet(BuildContext context, [Habit? habit]) {
  if (MediaQuery.disableAnimationsOf(context)) {
    return Navigator.of(context).push(
      PageRouteBuilder<_HabitInput>(
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (_, _, _) => NewHabit(habit: habit),
      ),
    );
  }
  return showCupertinoSheet<_HabitInput>(
    context: context,
    showDragHandle: true,
    scrollableBuilder: (_, controller) =>
        NewHabit(habit: habit, controller: controller),
  );
}

// Keep page identity and content when accessibility changes mid-transition.
class _MotionPage extends CupertinoPage<void> {
  const _MotionPage({
    required super.key,
    required super.child,
    required this.reduced,
  });
  final bool reduced;
  @override
  Route<void> createRoute(BuildContext context) => _MotionRoute(this);
}

class _MotionRoute extends CupertinoPageRoute<void> {
  _MotionRoute(_MotionPage page)
    : super(
        settings: page,
        builder: (ctx) => (ModalRoute.settingsOf(ctx)! as _MotionPage).child,
      );
  bool get reduced => (settings as _MotionPage).reduced;
  @override
  Duration get transitionDuration =>
      reduced ? Duration.zero : super.transitionDuration;
  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return super.buildTransitions(
      context,
      animation,
      secondaryAnimation,
      child,
    );
  }
}

enum _Spring { quick, slide, surface }

const _intensities = ['Спокойное', 'Мягкое', 'Выразительное'];
int get _intensity =>
    int.tryParse(appearance.value['motion'] ?? '')?.clamp(0, 2) ?? 1;

class _Physics extends StatefulWidget {
  const _Physics(
    this.target,
    this.builder, {
    this.kind = _Spring.quick,
    this.child,
    this.pressing = false,
    this.intensity,
  });
  final double target;
  final _Spring kind;
  final bool pressing;
  final int? intensity;
  final Widget? child;
  final Widget Function(double, double, Widget?) builder;
  @override
  State<_Physics> createState() => _PhysicsState();
}

class _PhysicsState extends State<_Physics>
    with SingleTickerProviderStateMixin {
  late final controller = AnimationController.unbounded(
    vsync: this,
    value: widget.target,
  );
  bool reduced = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    reduced = MediaQuery.disableAnimationsOf(context);
    if (reduced) controller.value = widget.target;
  }

  @override
  void didUpdateWidget(_Physics old) {
    super.didUpdateWidget(old);
    if (old.target == widget.target) return;
    final end = widget.target;
    if (reduced) {
      controller.value = end;
      return;
    }
    final mode = widget.intensity ?? _intensity;
    if (widget.pressing || mode == 0) {
      controller.animateTo(
        end,
        curve: _settle,
        duration: Duration(milliseconds: widget.pressing ? 85 : 135),
      );
      return;
    }
    final (k, r) = switch (widget.kind) {
      _Spring.quick => (560.0, mode == 2 ? .70 : .78),
      _Spring.slide => (360.0, .82),
      _Spring.surface => (280.0, .95),
    };
    final sim = SpringSimulation(
      SpringDescription.withDampingRatio(mass: 1, stiffness: k, ratio: r),
      controller.value,
      end,
      controller.velocity,
    );
    controller.animateWith(sim).whenCompleteOrCancel(() {
      if (mounted &&
          widget.target == end &&
          !controller.isAnimating &&
          controller.value != end) {
        controller.value = end;
      }
    });
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: controller,
    child: widget.child,
    builder: (_, child) =>
        widget.builder(controller.value, controller.velocity, child),
  );
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }
}

// Pointer events bubble from the innermost control. Claim each pointer once.
class _Press extends StatefulWidget {
  const _Press({
    super.key,
    required this.child,
    this.factor = .95,
    this.intensity,
  });
  final Widget child;
  final double factor;
  final int? intensity;
  @override
  State<_Press> createState() => _PressState();
}

class _PressState extends State<_Press> {
  static final claimed = <int>{};
  int? pointer;
  Offset? origin;
  void release(PointerEvent e) {
    if (e.pointer != pointer) return;
    claimed.remove(pointer);
    setState(() {
      pointer = null;
      origin = null;
    });
  }

  @override
  void dispose() {
    claimed.remove(pointer);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final active = pointer != null;
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (e) {
        if (pointer == null && claimed.add(e.pointer)) {
          setState(() {
            pointer = e.pointer;
            origin = e.position;
          });
        }
      },
      onPointerMove: (e) {
        if (origin != null && (origin! - e.position).distance > 8) release(e);
      },
      onPointerUp: release,
      onPointerCancel: release,
      child: _Physics(
        active ? widget.factor : 1,
        (s, _, child) =>
            Transform.scale(scale: s, transformHitTests: false, child: child),
        intensity: widget.intensity,
        kind: widget.factor > .97 ? _Spring.surface : _Spring.quick,
        pressing: active,
        child: widget.child,
      ),
    );
  }
}

class _ModeBody extends StatefulWidget {
  const _ModeBody(this.index, this.child);
  final int index;
  final Widget child;
  @override
  State<_ModeBody> createState() => _ModeBodyState();
}

class _ModeBodyState extends State<_ModeBody>
    with SingleTickerProviderStateMixin {
  late final fade = AnimationController(vsync: this, value: 1);
  int direction = 1;
  bool reduced = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    reduced = MediaQuery.disableAnimationsOf(context);
    if (reduced) fade.value = 1;
  }

  @override
  void didUpdateWidget(_ModeBody old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index && !reduced) {
      direction = (widget.index - old.index).sign;
      fade.duration = Duration(milliseconds: _intensity == 0 ? 125 : 200);
      fade.forward(from: 0);
    }
  }

  @override
  void dispose() {
    fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: fade,
    child: widget.child,
    builder: (_, child) {
      final t = _settle.transform(fade.value);
      return Transform.translate(
        offset: Offset(direction * 8 * (1 - t), 0),
        child: Opacity(opacity: .55 + .45 * t, child: child),
      );
    },
  );
}

class _Swap extends StatelessWidget {
  const _Swap(this.identity, this.child);
  final Object identity;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final current = KeyedSubtree(key: ValueKey(identity), child: child);
    if (MediaQuery.disableAnimationsOf(context)) return current;
    return AnimatedSwitcher(
      duration: _motionTime(context, 180),
      reverseDuration: _motionTime(context, 100),
      switchInCurve: _settle,
      switchOutCurve: Curves.easeIn,
      layoutBuilder: (current, old) => Stack(
        alignment: Alignment.center,
        fit: StackFit.loose,
        children: [
          for (final previous in old.reversed.take(1))
            ExcludeSemantics(child: IgnorePointer(child: previous)),
          ?current,
        ],
      ),
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: ScaleTransition(
          scale: animation.drive(Tween(begin: .88, end: 1.0)),
          child: child,
        ),
      ),
      child: current,
    );
  }
}

// Only today's cell needs a controller. The rest of the history stays static.
class _LiveDot extends StatefulWidget {
  const _LiveDot({
    required super.key,
    required this.value,
    required this.child,
  });
  final int value;
  final Widget child;
  @override
  State<_LiveDot> createState() => _LiveDotState();
}

class _LiveDotState extends State<_LiveDot>
    with SingleTickerProviderStateMixin {
  bool reduced = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    reduced = MediaQuery.disableAnimationsOf(context);
    if (reduced) pulse.value = 1;
  }

  late final pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 310),
  );
  @override
  void didUpdateWidget(_LiveDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value > oldWidget.value && !reduced) {
      pulse.forward(from: 0);
    }
  }

  @override
  void dispose() {
    pulse.dispose();
    super.dispose();
  }

  late final scale = pulse.drive(
    TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(
          begin: 1.0,
          end: 1.12,
        ).chain(CurveTween(curve: Curves.easeOut)),
        weight: 34,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.12, end: 1.0).chain(CurveTween(curve: _settle)),
        weight: 66,
      ),
    ]),
  );
  @override
  Widget build(BuildContext context) =>
      ScaleTransition(scale: scale, child: widget.child);
}

class _MotionPicker extends StatefulWidget {
  const _MotionPicker(this.initial);
  final int initial;
  @override
  State<_MotionPicker> createState() => _MotionPickerState();
}

class _MotionPickerState extends State<_MotionPicker> {
  late int index = widget.initial;
  bool done = false;
  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (int i = 0; i < 3; i++)
            ListTile(
              title: Text(_intensities[i]),
              selected: index == i,
              trailing: index == i ? const Icon(Icons.check) : null,
              onTap: () => setState(() {
                index = i;
                done = !done;
              }),
            ),
          _Press(
            intensity: index,
            child: OutlinedButton.icon(
              onPressed: () => setState(() => done = !done),
              icon: SizedBox.square(
                dimension: 24,
                child: _Physics(
                  done ? 1 : 0,
                  (v, _, _) => CircularProgressIndicator(
                    value: v.clamp(0, 1),
                    backgroundColor: Theme.of(context).dividerColor,
                  ),
                  intensity: index,
                ),
              ),
              label: const Text('Попробовать'),
            ),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, index),
            child: const Text('Готово'),
          ),
          const SizedBox(height: 16),
        ],
      ),
    ),
  );
}

class _TodayHeader extends SliverPersistentHeaderDelegate {
  _TodayHeader(this.day, this.done, this.total, this.scale, this.showTotal);
  final int day, done, total;
  final double scale;
  final bool showTotal;
  @override
  double get minExtent => 44 * scale;
  @override
  double get maxExtent => minExtent + 44 * scale;
  @override
  Widget build(BuildContext context, double offset, bool overlapsContent) {
    final t = (offset / (maxExtent - minExtent)).clamp(0.0, 1.0);
    final colors = Theme.of(context).colorScheme;
    final solid = MediaQuery.highContrastOf(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface.withValues(alpha: solid ? 1 : t),
        border: Border(
          bottom: BorderSide(
            color: colors.outlineVariant.withValues(alpha: .65 * t),
            width: .5,
          ),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'Сегодня',
                        style: TextStyle(
                          fontSize: 32 - 12 * t,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -.6,
                        ),
                      ),
                    ),
                  ),
                  if (t < 1)
                    ClipRect(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        heightFactor: 1 - t,
                        child: Opacity(
                          opacity: 1 - t,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '${weekdays[dateOf(day).weekday - 1]}, ${label(day)}',
                              style: TextStyle(
                                color: colors.onSurfaceVariant,
                                fontSize: 15,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (showTotal && total > 0)
              Flexible(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Tooltip(
                      message: 'Выполнено сегодня',
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox.square(
                            dimension: 20,
                            child: _Physics(
                              done / total,
                              (v, _, _) => CircularProgressIndicator(
                                value: v.clamp(0, 1),
                                strokeWidth: 3,
                                strokeCap: StrokeCap.round,
                                backgroundColor: colors.outlineVariant,
                              ),
                              kind: _Spring.slide,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            '$done из $total',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 17,
                              fontFeatures: [ui.FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(_TodayHeader old) =>
      old.day != day ||
      old.done != done ||
      old.total != total ||
      old.scale != scale ||
      old.showTotal != showTotal;
}

class _Check extends StatefulWidget {
  const _Check(this.sequence, this.done, this.icon);
  final int sequence;
  final bool done;
  final Widget icon;
  @override
  State<_Check> createState() => _CheckState();
}

class _CheckState extends State<_Check> {
  bool draw = false;
  @override
  void didUpdateWidget(_Check old) {
    super.didUpdateWidget(old);
    draw = widget.done && !old.done && widget.sequence > old.sequence;
  }

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    key: ValueKey(widget.sequence),
    tween: Tween(begin: draw ? 0.0 : 1.0, end: 1.0),
    duration: _motionTime(context, 175),
    curve: _settle,
    child: widget.icon,
    builder: (_, v, child) => ClipRect(
      child: Align(
        alignment: Alignment.centerLeft,
        widthFactor: v,
        child: child,
      ),
    ),
  );
}

class _Ring extends StatelessWidget {
  const _Ring(this.value, this.color);
  final double value;
  final Color color;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(1.5),
    child: CircularProgressIndicator(
      value: value.clamp(0, 1),
      strokeWidth: 2.5,
      color: color,
      backgroundColor: color.withValues(alpha: .2),
      strokeCap: StrokeCap.round,
    ),
  );
}
