part of 'today.dart';

const _settle = Curves.easeOutCubic;

Duration _motionTime(BuildContext context, int milliseconds) =>
    MediaQuery.disableAnimationsOf(context)
    ? Duration.zero
    : Duration(milliseconds: milliseconds);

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

// Keep the same page stack when the system's motion preference changes.
class _InstantPage extends Page<void> {
  const _InstantPage({required super.key, required this.child});
  final Widget child;

  @override
  Route<void> createRoute(BuildContext context) => PageRouteBuilder<void>(
    settings: this,
    transitionDuration: Duration.zero,
    reverseTransitionDuration: Duration.zero,
    pageBuilder: (ctx, _, _) =>
        (ModalRoute.settingsOf(ctx)! as _InstantPage).child,
  );
}

// The listener leaves drag, tap and long-press recognition to the original control.
class _Press extends StatefulWidget {
  const _Press({super.key, required this.child, this.factor = .94});
  final Widget child;
  final double factor;

  @override
  State<_Press> createState() => _PressState();
}

class _PressState extends State<_Press> {
  Offset? origin;
  void release() {
    if (origin != null) setState(() => origin = null);
  }

  @override
  Widget build(BuildContext context) {
    final active = origin != null;
    return Listener(
      onPointerDown: (e) => setState(() => origin = e.position),
      onPointerMove: (e) {
        if (origin != null && (origin! - e.position).distance > 10) release();
      },
      onPointerCancel: (_) => release(),
      onPointerUp: (_) => release(),
      child: AnimatedScale(
        duration: _motionTime(context, active ? 85 : 260),
        curve: active ? Curves.easeOut : Curves.easeOutBack,
        scale: active ? widget.factor : 1,
        child: widget.child,
      ),
    );
  }
}

class _Swap extends StatelessWidget {
  const _Swap(this.identity, this.child, {this.page = false});
  final Object identity;
  final Widget child;
  final bool page;

  @override
  Widget build(BuildContext context) {
    final current = KeyedSubtree(key: ValueKey(identity), child: child);
    if (MediaQuery.disableAnimationsOf(context)) return current;
    return AnimatedSwitcher(
      duration: Duration(milliseconds: page ? 260 : 200),
      reverseDuration: Duration(milliseconds: page ? 145 : 110),
      switchInCurve: _settle,
      switchOutCurve: Curves.easeIn,
      layoutBuilder: (current, old) => Stack(
        alignment: Alignment.center,
        fit: page ? StackFit.expand : StackFit.loose,
        children: [
          for (final previous in old)
            ExcludeSemantics(child: IgnorePointer(child: previous)),
          ?current,
        ],
      ),
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: ScaleTransition(
          scale: animation.drive(Tween(begin: page ? .975 : .78, end: 1.0)),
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
  late final pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 310),
  );
  @override
  void didUpdateWidget(_LiveDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value &&
        !MediaQuery.disableAnimationsOf(context)) {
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
          end: 1.19,
        ).chain(CurveTween(curve: Curves.easeOut)),
        weight: 34,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.19, end: 1.0).chain(CurveTween(curve: _settle)),
        weight: 66,
      ),
    ]),
  );
  @override
  Widget build(BuildContext context) =>
      ScaleTransition(scale: scale, child: widget.child);
}
