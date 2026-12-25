import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart' as m;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart' as p;

/// The UI's motion and surfaces are intentionally independent of reminder data.
/// Continuous corners, layered cards and responsive sheets are inspired by
/// FlClash's Prism UI design (https://github.com/concord-net/FlClash).
Duration motionDuration(BuildContext context, [int milliseconds = 240]) =>
    MediaQuery.disableAnimationsOf(context)
    ? Duration.zero
    : Duration(milliseconds: milliseconds);

RoundedSuperellipseBorder continuous(
  double radius, {
  BorderSide side = BorderSide.none,
}) => RoundedSuperellipseBorder(
  borderRadius: BorderRadius.circular(radius),
  side: side,
);

const figures = [FontFeature.tabularFigures()];

class MotionCard extends StatelessWidget {
  const MotionCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.radius = 26,
    this.color,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = p.Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final shape = continuous(radius);
    final fill =
        color ?? (dark ? const Color(0xff1b1b1d) : scheme.surfaceBright);
    final surface = DecoratedBox(
      decoration: ShapeDecoration(
        color: fill,
        shape: shape,
        shadows: [
          BoxShadow(
            color: const Color(0xFF000000).withValues(alpha: dark ? .20 : .035),
            blurRadius: 3,
            offset: const Offset(0, 1),
          ),
          BoxShadow(
            color: const Color(0xFF000000).withValues(alpha: dark ? .16 : .055),
            blurRadius: 20,
            offset: const Offset(0, 7),
            spreadRadius: -7,
          ),
        ],
      ),
      child: p.Surface(
        shape: shape,
        color: fill,
        child: Padding(padding: padding, child: child),
      ),
    );
    return onTap == null
        ? surface
        : SpringPress(shape: shape, onTap: onTap!, child: surface);
  }
}

/// InkWell preserves mouse, keyboard, focus and screen-reader activation; the
/// scale animation is purely visual and respects reduced-motion preferences.
class SpringPress extends StatefulWidget {
  const SpringPress({
    super.key,
    required this.child,
    required this.onTap,
    this.shape = const RoundedSuperellipseBorder(
      borderRadius: BorderRadius.all(Radius.circular(20)),
    ),
    this.selected,
  });

  final Widget child;
  final VoidCallback onTap;
  final ShapeBorder shape;
  final bool? selected;

  @override
  State<SpringPress> createState() => _SpringPressState();
}

class _SpringPressState extends State<SpringPress> {
  bool pressed = false;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: widget.selected,
    child: AnimatedScale(
      scale: pressed && !MediaQuery.disableAnimationsOf(context) ? .967 : 1,
      duration: motionDuration(context, pressed ? 100 : 270),
      curve: pressed ? Curves.easeOut : Curves.easeOutBack,
      child: m.Material(
        type: m.MaterialType.transparency,
        shape: widget.shape,
        child: m.InkWell(
          customBorder: widget.shape,
          onTap: widget.onTap,
          onHighlightChanged: (value) {
            if (mounted) setState(() => pressed = value);
          },
          child: widget.child,
        ),
      ),
    ),
  );
}

class PageMotion extends StatelessWidget {
  const PageMotion({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: motionDuration(context, 260),
    switchInCurve: Curves.easeOutCubic,
    switchOutCurve: Curves.easeInCubic,
    layoutBuilder: (current, previous) => Stack(
      fit: StackFit.expand,
      children: [
        for (final old in previous)
          IgnorePointer(child: ExcludeSemantics(child: old)),
        if (current != null) current,
      ],
    ),
    transitionBuilder: (child, animation) => FadeTransition(
      opacity: animation,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, .025),
          end: Offset.zero,
        ).animate(animation),
        child: child,
      ),
    ),
    child: child,
  );
}

/// Editors open as cards on desktop and as full-height draggable modal sheets
/// on small screens. Both routes return the same typed result to the caller.
Future<T?> showEditor<T>(BuildContext context, WidgetBuilder builder) {
  if (MediaQuery.sizeOf(context).width >= 700) {
    return m.showDialog<T>(context: context, builder: builder);
  }
  final scheme = p.Theme.of(context).colorScheme;
  return m.showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: scheme.surfaceBright,
    shape: const RoundedSuperellipseBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(34)),
    ),
    builder: (context) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: FractionallySizedBox(
        heightFactor: .93,
        child: SafeArea(top: false, child: builder(context)),
      ),
    ),
  );
}

class EditorPanel extends StatelessWidget {
  const EditorPanel({
    super.key,
    required this.title,
    required this.content,
    required this.actions,
  });

  final Widget title;
  final Widget content;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.sizeOf(context).width >= 700) {
      return m.AlertDialog(
        shape: continuous(30),
        title: title,
        content: content,
        actions: actions,
      );
    }
    final scheme = p.Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 0, 22, 16),
          child: DefaultTextStyle.merge(
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
            child: title,
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            child: content,
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          decoration: BoxDecoration(
            color: scheme.surfaceBright,
            border: Border(top: BorderSide(color: scheme.outlineVariant)),
          ),
          child: Wrap(
            alignment: WrapAlignment.end,
            spacing: 10,
            runSpacing: 8,
            children: actions,
          ),
        ),
      ],
    );
  }
}
