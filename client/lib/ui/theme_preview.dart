import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart' as p;

import 'motion.dart';

/// Small previews use the same accent and navigation style as the live view.
class ThemePreview extends StatelessWidget {
  const ThemePreview({
    super.key,
    required this.mode,
    required this.seed,
    required this.black,
    required this.floating,
  });

  final p.ThemeMode mode;
  final Color seed;
  final bool black, floating;

  Widget screen(Brightness brightness) {
    final s = p.ColorScheme.fromSeed(
      seedColor: seed,
      brightness: brightness,
      style: p.ColorStyle.soft,
    );
    return ColoredBox(
      color: black && brightness == Brightness.dark
          ? const Color(0xff000000)
          : s.surfaceContainerLow,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(7, 8, 7, 4),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    height: 5,
                    decoration: ShapeDecoration(
                      shape: continuous(3),
                      color: s.onSurface,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: s.primary,
                  ),
                ),
              ],
            ),
          ),
          for (int i = 0; i < 2; i++)
            Container(
              height: 13,
              margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: ShapeDecoration(
                color: i == 0 ? s.primaryContainer : s.surfaceContainerHighest,
                shape: continuous(5),
              ),
            ),
          const Spacer(),
          Container(
            height: 14,
            margin: floating
                ? const EdgeInsets.fromLTRB(6, 0, 6, 5)
                : EdgeInsets.zero,
            decoration: ShapeDecoration(
              shape: continuous(floating ? 8 : 0),
              color: s.surfaceContainerHighest,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (int i = 0; i < 3; i++)
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i == 0 ? s.primary : s.outline,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 74,
    height: 80,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(13),
      child: Stack(
        fit: StackFit.expand,
        children: [
          screen(mode == p.ThemeMode.dark ? Brightness.dark : Brightness.light),
          if (mode == p.ThemeMode.system)
            Align(
              alignment: Alignment.centerRight,
              child: ClipRect(
                child: Align(
                  alignment: Alignment.centerRight,
                  widthFactor: .5,
                  child: screen(Brightness.dark),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}
