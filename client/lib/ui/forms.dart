import 'package:flutter/widgets.dart';
import 'package:flutter/material.dart' as m;
import 'package:prism_ui/prism_ui.dart' as p;
import 'package:prism_ui/icons/icons.dart' show Glyph, GlyphIcon;

import 'app_glyphs.dart';
import 'motion.dart';

Future<T?> showEditor<T>(BuildContext context, WidgetBuilder builder) =>
    p.showFormSheet<T>(context: context, builder: builder);

class Pane extends StatelessWidget {
  const Pane({super.key, required this.child, this.radius = 20});
  final Widget child;
  final double radius;
  @override
  Widget build(BuildContext context) {
    final s = p.Theme.of(context).colorScheme;
    if (!p.LiquidGlassScope.of(context)) {
      return p.Surface(
        color: s.surfaceContainerHigh,
        shape: continuous(radius),
        child: child,
      );
    }
    return p.LiquidGlass(
      style: p.LiquidGlassStyle.regular(s),
      borderRadius: BorderRadius.circular(radius),
      child: child,
    );
  }
}

class EditorPanel extends StatelessWidget {
  const EditorPanel({
    super.key,
    required this.title,
    required this.onSave,
    required this.children,
    this.saveLabel = 'Сохранить',
    this.error,
  });
  final String title, saveLabel;
  final String? error;
  final VoidCallback onSave;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    final s = p.Theme.of(context).colorScheme;
    Widget button(
      String label,
      Glyph glyph,
      VoidCallback tap, {
      bool primary = false,
    }) {
      final icon = SizedBox.square(
        dimension: 48,
        child: Center(
          child: GlyphIcon(
            glyph,
            size: 24,
            color: primary ? s.onPrimary : s.onSurface,
          ),
        ),
      );
      return m.Tooltip(
        message: label,
        child: Semantics(
          button: true,
          label: label,
          child: SpringPress(
            shape: const CircleBorder(),
            onTap: tap,
            child: primary
                ? DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: s.primary,
                    ),
                    child: icon,
                  )
                : Pane(radius: 24, child: icon),
          ),
        ),
      );
    }

    return m.Material(
      type: m.MaterialType.transparency,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
            child: Row(
              children: [
                button(
                  'Закрыть',
                  AppGlyphs.close,
                  () => Navigator.of(context).pop(),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Text(
                      title,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: s.onSurface,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                button(saveLabel, AppGlyphs.check, onSave, primary: true),
              ],
            ),
          ),
          if (error != null)
            Semantics(
              liveRegion: true,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 6,
                ),
                child: Text(error!, style: TextStyle(color: s.error)),
              ),
            ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: children,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Widget sectionPanel(String? label, List<Widget> rows) => Builder(
  builder: (context) {
    final s = p.Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (label != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 17, 14, 7),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: s.onSurfaceVariant,
              ),
            ),
          )
        else
          const SizedBox(height: 12),
        Pane(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, row) in rows.indexed) ...[
                if (i != 0)
                  m.Divider(
                    indent: 15,
                    height: 1,
                    color: s.outlineVariant.withValues(alpha: .5),
                  ),
                row,
              ],
            ],
          ),
        ),
      ],
    );
  },
);

class FormLine extends StatelessWidget {
  const FormLine(this.label, this.child, {super.key, this.tap});
  final String label;
  final Widget child;
  final VoidCallback? tap;
  @override
  Widget build(BuildContext context) {
    final s = p.Theme.of(context).colorScheme;
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 50),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        child: LayoutBuilder(
          builder: (_, box) => Row(
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: box.maxWidth * .46),
                child: Text(
                  label,
                  style: TextStyle(
                    color: s.onSurface,
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(child: child),
            ],
          ),
        ),
      ),
    );
    return tap == null
        ? row
        : p.PressSurface(
            fill: const Color(0x00000000),
            shape: continuous(16),
            onPressed: tap,
            childFills: true,
            child: row,
          );
  }
}

class InlineField extends StatefulWidget {
  const InlineField(
    this.controller,
    this.label, {
    super.key,
    this.hint = 'Введите текст',
    this.secret = false,
    this.lines = 1,
    this.autofocus = false,
  });
  final TextEditingController controller;
  final String label, hint;
  final bool secret, autofocus;
  final int lines;
  @override
  State<InlineField> createState() => _InlineFieldState();
}

class _InlineFieldState extends State<InlineField> {
  final focus = FocusNode();
  bool reveal = false;
  @override
  void dispose() {
    focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = p.Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: focus,
      builder: (context, child) => AnimatedContainer(
        duration: motionDuration(context, 150),
        decoration: ShapeDecoration(
          shape: continuous(
            16,
            side: BorderSide(
              width: 1.5,
              color: focus.hasFocus ? s.primary : const Color(0x00000000),
            ),
          ),
        ),
        child: child,
      ),
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => focus.requestFocus(),
        child: FormLine(
          widget.label,
          Row(
            children: [
              Expanded(
                child: Semantics(
                  label: widget.label,
                  child: p.TextField(
                    controller: widget.controller,
                    focusNode: focus,
                    autofocus: widget.autofocus,
                    obscureText: widget.secret && !reveal,
                    autocorrect: !widget.secret,
                    enableSuggestions: !widget.secret,
                    textAlign: TextAlign.end,
                    maxLines: widget.lines,
                    minLines: 1,
                    decoration: p.InputDecoration.collapsed(
                      hintText: widget.hint,
                    ),
                  ),
                ),
              ),
              if (widget.secret)
                p.IconButton(
                  onPressed: () => setState(() => reveal = !reveal),
                  icon: GlyphIcon(
                    reveal ? AppGlyphs.eyeOff : AppGlyphs.eye,
                    size: 19,
                    color: s.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

Widget valueLine(
  String label,
  String value,
  Glyph glyph,
  VoidCallback tap, {
  Widget? leading,
}) => Builder(
  builder: (context) {
    final s = p.Theme.of(context).colorScheme;
    return FormLine(
      label,
      Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          if (leading != null) ...[leading, const SizedBox(width: 6)],
          Flexible(
            child: Text(
              value,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: s.onSurfaceVariant, fontSize: 15),
            ),
          ),
          const SizedBox(width: 6),
          GlyphIcon(glyph, size: 17, color: s.onSurfaceVariant),
        ],
      ),
      tap: tap,
    );
  },
);

Widget options(
  String label,
  String value,
  Map<String, String> items,
  ValueChanged<String> select, {
  Widget? leading,
  Map<String, Widget>? icons,
}) => p.PopupAnchor(
  targetBuilder: (open) => valueLine(
    label,
    items[value] ?? 'Выбрать',
    AppGlyphs.picker,
    open,
    leading: leading,
  ),
  popupBuilder: (_) => p.PopupMenu(
    items: [
      for (final option in items.entries)
        p.PopupMenuItem(
          label: option.value,
          leading: icons?[option.key],
          checked: option.key == value,
          onPressed: () => select(option.key),
        ),
    ],
  ),
);

Widget moreMenu(List<p.PopupMenuItem> items) => p.PopupAnchor(
  bare: true,
  targetBuilder: (open) => m.Tooltip(
    message: 'Действия',
    child: p.PressSurface(
      fill: const Color(0x00000000),
      shape: continuous(18),
      onPressed: open,
      childFills: true,
      child: const Pane(
        radius: 18,
        child: SizedBox.square(
          dimension: 36,
          child: Center(child: GlyphIcon(AppGlyphs.more, size: 22)),
        ),
      ),
    ),
  ),
  popupBuilder: (_) => p.PopupMenu(items: items),
);
