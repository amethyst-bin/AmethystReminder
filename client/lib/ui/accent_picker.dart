import 'package:flutter/material.dart' as m;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart' as p;

import 'forms.dart';
import 'theme_preview.dart';

class AccentPicker extends StatefulWidget {
  const AccentPicker({
    super.key,
    required this.initial,
    required this.black,
    required this.floating,
  });
  final Color initial;
  final bool black, floating;
  @override
  State<AccentPicker> createState() => _AccentPickerState();
}

class _AccentPickerState extends State<AccentPicker> {
  late m.HSVColor hsv = m.HSVColor.fromColor(widget.initial);
  String get code =>
      '#${hsv.toColor().toARGB32().toRadixString(16).substring(2).toUpperCase()}';
  late final hex = TextEditingController(text: code);
  String? error;

  @override
  void dispose() {
    hex.dispose();
    super.dispose();
  }

  void update(m.HSVColor value) {
    setState(() {
      hsv = value;
      error = null;
      hex.value = TextEditingValue(
        text: code,
        selection: TextSelection.collapsed(offset: code.length),
      );
    });
  }

  Color? parse(String value) {
    final digits = value.trim().replaceFirst(RegExp('^#'), '');
    if (!RegExp(r'^[a-fA-F0-9]{6}$').hasMatch(digits)) return null;
    return Color(0xff000000 | int.parse(digits, radix: 16));
  }

  void save() {
    final color = parse(hex.text);
    if (color == null) {
      setState(() => error = 'Введи шесть цифр HEX, например #9568CE');
      return;
    }
    Navigator.pop(context, color.toARGB32());
  }

  Widget marker(Color color) => Container(
    width: 22,
    height: 22,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: color,
      border: Border.all(color: m.Colors.white, width: 3),
      boxShadow: const [BoxShadow(color: Color(0x70000000), blurRadius: 5)],
    ),
  );

  Widget spectrum({required bool hue}) {
    final tone = hsv.withValue(1).withSaturation(1).toColor();
    return LayoutBuilder(
      builder: (context, box) {
        const offset = 12.0;
        final width = box.maxWidth - 2 * offset;
        final height = hue ? 24.0 : 156.0;
        void pick(Offset point) {
          final x = ((point.dx - offset) / width).clamp(0.0, 1.0);
          final y = ((point.dy - offset) / height).clamp(0.0, 1.0);
          update(
            hue ? hsv.withHue(x * 360) : hsv.withSaturation(x).withValue(1 - y),
          );
        }

        return GestureDetector(
          key: ValueKey(hue ? 'hue' : 'saturation-value'),
          behavior: HitTestBehavior.opaque,
          onTapUp: (event) => pick(event.localPosition),
          onPanStart: (event) => pick(event.localPosition),
          onPanUpdate: (event) => pick(event.localPosition),
          child: SizedBox(
            height: height + 2 * offset,
            child: Stack(
              children: [
                Positioned.fill(
                  child: Padding(
                    padding: const EdgeInsets.all(offset),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: hue
                                ? [
                                    for (int i = 0; i <= 6; i++)
                                      m.HSVColor.fromAHSV(
                                        1,
                                        i * 60,
                                        1,
                                        1,
                                      ).toColor(),
                                  ]
                                : [m.Colors.white, tone],
                          ),
                        ),
                        child: hue
                            ? null
                            : const DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Color(0x00000000),
                                      Color(0xff000000),
                                    ],
                                  ),
                                ),
                              ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 1 + width * (hue ? hsv.hue / 360 : hsv.saturation),
                  top: 1 + height * (hue ? 0.5 : 1 - hsv.value),
                  child: marker(hue ? tone : hsv.toColor()),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final color = hsv.toColor();
    return EditorPanel(
      title: 'Свой цвет',
      onSave: save,
      error: error,
      children: [
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            ThemePreview(
              mode: p.ThemeMode.light,
              seed: color,
              black: widget.black,
              floating: widget.floating,
            ),
            Container(
              height: 60,
              width: 60,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color,
                border: Border.all(
                  color: p.Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
            ),
            ThemePreview(
              mode: p.ThemeMode.dark,
              seed: color,
              black: widget.black,
              floating: widget.floating,
            ),
          ],
        ),
        const SizedBox(height: 16),
        Pane(
          child: Column(
            children: [
              spectrum(hue: false),
              spectrum(hue: true),
              FormLine(
                'HEX',
                p.TextField(
                  controller: hex,
                  autocorrect: false,
                  enableSuggestions: false,
                  textAlign: TextAlign.end,
                  onChanged: (value) {
                    final next = parse(value);
                    setState(() {
                      error = null;
                      if (next != null) hsv = m.HSVColor.fromColor(next);
                    });
                  },
                  decoration: const p.InputDecoration.collapsed(
                    hintText: '#9568CE',
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        p.TextButton(
          onPressed: () => update(m.HSVColor.fromColor(widget.initial)),
          child: const Text('Вернуть исходный цвет'),
        ),
      ],
    );
  }
}
