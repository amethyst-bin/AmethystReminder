// SPDX-License-Identifier: GPL-3.0-only
// Selected glyphs from concord-net/FlClash, lib/ui/icons/app_glyphs.dart
// 3bd22c49e67c1ae805a6278d102bd317435ad844, FlClash contributors.
// Adapted 2026-12-25 for the Amethyst Reminder navigation and settings.
import 'dart:math' as math;

import 'package:prism_ui/icons/icons.dart';

abstract final class AppGlyphs {
  static const dashboard = Glyph([
    GlyphBox(3.5, 3.5, 10.5, 11.5, 2),
    GlyphBox(13.5, 3.5, 20.5, 9.5, 2),
    GlyphBox(3.5, 14.5, 10.5, 20.5, 2),
    GlyphBox(13.5, 12.5, 20.5, 20.5, 2),
  ]);
  static const profiles = Glyph([
    GlyphPolyline([
      GlyphVertex(5, 3, 2.5),
      GlyphVertex(13.5, 3, 1),
      GlyphVertex(19, 8.5, 1),
      GlyphVertex(19, 21, 2.5),
      GlyphVertex(5, 21, 2.5),
    ], closed: true),
    GlyphPolyline([
      GlyphVertex(13.5, 3.2),
      GlyphVertex(13.5, 8.5, 1.5),
      GlyphVertex(18.8, 8.5),
    ], role: GlyphRole.detail),
    GlyphPolyline([
      GlyphVertex(8.5, 12.5),
      GlyphVertex(15.5, 12.5),
    ], role: GlyphRole.detail),
    GlyphPolyline([
      GlyphVertex(8.5, 16),
      GlyphVertex(13, 16),
    ], role: GlyphRole.detail),
  ]);
  static const clock = Glyph([
    GlyphCircle(12, 12, 8.8),
    GlyphPolyline([
      GlyphVertex(12, 7.2),
      GlyphVertex(12, 12, 0.6),
      GlyphVertex(15.2, 14),
    ], role: GlyphRole.detail),
  ]);
  static const devices = Glyph([
    GlyphPolyline([
      GlyphVertex(11.4, 14.5),
      GlyphVertex(4, 14.5, 2),
      GlyphVertex(4, 4, 2),
      GlyphVertex(18.8, 4, 2),
      GlyphVertex(18.8, 6.4),
    ], role: GlyphRole.line),
    GlyphPolyline([
      GlyphVertex(2.9, 18.2),
      GlyphVertex(11.4, 18.2),
    ], role: GlyphRole.line),
    GlyphBox(15, 10, 20.8, 20.5, 2),
  ]);
  static const settings = Glyph([
    GlyphPolyline([
      GlyphVertex(9.87, 5.44, 0.6),
      GlyphVertex(10.09, 3, 0.9),
      GlyphVertex(13.91, 3, 0.9),
      GlyphVertex(14.13, 5.44, 0.6),
      GlyphVertex(16.62, 6.87, 0.6),
      GlyphVertex(18.84, 5.84, 0.9),
      GlyphVertex(20.75, 9.16, 0.9),
      GlyphVertex(18.75, 10.57, 0.6),
      GlyphVertex(18.75, 13.43, 0.6),
      GlyphVertex(20.75, 14.84, 0.9),
      GlyphVertex(18.84, 18.16, 0.9),
      GlyphVertex(16.62, 17.13, 0.6),
      GlyphVertex(14.13, 18.56, 0.6),
      GlyphVertex(13.91, 21, 0.9),
      GlyphVertex(10.09, 21, 0.9),
      GlyphVertex(9.87, 18.56, 0.6),
      GlyphVertex(7.38, 17.13, 0.6),
      GlyphVertex(5.16, 18.16, 0.9),
      GlyphVertex(3.25, 14.84, 0.9),
      GlyphVertex(5.25, 13.43, 0.6),
      GlyphVertex(5.25, 10.57, 0.6),
      GlyphVertex(3.25, 9.16, 0.9),
      GlyphVertex(5.16, 5.84, 0.9),
      GlyphVertex(7.38, 6.87, 0.6),
    ], closed: true),
    GlyphCircle(12, 12, 3, role: GlyphRole.detail),
  ]);
  static const palette = Glyph([
    GlyphPath(
      'M20.59 13.9A8.8 8.8 0 1 0 13.9 20.59A1.2 1.2 0 0 0 14.83 19.28A4 4 0 0 1 19.28 14.83A1.2 1.2 0 0 0 20.59 13.9Z',
    ),
    GlyphCircle(7.54, 13.89, 1.4, role: GlyphRole.detail, solid: true),
    GlyphCircle(7.96, 9.32, 1.4, role: GlyphRole.detail, solid: true),
    GlyphCircle(12, 7.15, 1.4, role: GlyphRole.detail, solid: true),
    GlyphCircle(16.04, 9.32, 1.4, role: GlyphRole.detail, solid: true),
  ]);
  static const liquidGlass = Glyph([
    GlyphPath(
      'M12 3.4C14.6 6.2 18.4 10.2 18.4 14.4A6.4 6.4 0 0 1 5.6 14.4'
      'C5.6 10.2 9.4 6.2 12 3.4Z',
    ),
    GlyphArc(
      12,
      14.4,
      3.4,
      math.pi * 0.6,
      math.pi * 0.36,
      role: GlyphRole.detail,
    ),
  ]);
  static const sun = Glyph([
    GlyphCircle(12, 12, 4),
    GlyphPolyline([
      GlyphVertex(12, 2.9),
      GlyphVertex(12, 4.4),
    ], role: GlyphRole.line),
    GlyphPolyline([
      GlyphVertex(12, 19.6),
      GlyphVertex(12, 21.1),
    ], role: GlyphRole.line),
    GlyphPolyline([
      GlyphVertex(2.9, 12),
      GlyphVertex(4.4, 12),
    ], role: GlyphRole.line),
    GlyphPolyline([
      GlyphVertex(19.6, 12),
      GlyphVertex(21.1, 12),
    ], role: GlyphRole.line),
    GlyphPolyline([
      GlyphVertex(5.57, 5.57),
      GlyphVertex(6.63, 6.63),
    ], role: GlyphRole.line),
    GlyphPolyline([
      GlyphVertex(18.43, 5.57),
      GlyphVertex(17.37, 6.63),
    ], role: GlyphRole.line),
    GlyphPolyline([
      GlyphVertex(5.57, 18.43),
      GlyphVertex(6.63, 17.37),
    ], role: GlyphRole.line),
    GlyphPolyline([
      GlyphVertex(18.43, 18.43),
      GlyphVertex(17.37, 17.37),
    ], role: GlyphRole.line),
  ]);
  static const lock = Glyph([
    GlyphBox(5, 10.5, 19, 20.8, 2.5),
    GlyphPath('M8.5 10.5V7A3.5 3.5 0 0 1 15.5 7V10.5', role: GlyphRole.line),
    GlyphPolyline([
      GlyphVertex(12, 14.4),
      GlyphVertex(12, 17),
    ], role: GlyphRole.detail),
  ]);
  static const add = Glyph([
    GlyphPolyline([
      GlyphVertex(12, 5),
      GlyphVertex(12, 19),
    ], role: GlyphRole.line),
    GlyphPolyline([
      GlyphVertex(5, 12),
      GlyphVertex(19, 12),
    ], role: GlyphRole.line),
  ]);
  static const edit = Glyph([
    GlyphPolyline([
      GlyphVertex(4, 20, 1),
      GlyphVertex(8.75, 18.75, 1),
      GlyphVertex(20.25, 7.25, 1.5),
      GlyphVertex(16.75, 3.75, 1.5),
      GlyphVertex(5.25, 15.25, 1),
    ], closed: true),
    GlyphPolyline([
      GlyphVertex(13.25, 7.25),
      GlyphVertex(16.75, 10.75),
    ], role: GlyphRole.detail),
  ]);
  static const check = Glyphs.check;
  static const eye = Glyphs.eye;
  static const eyeOff = Glyphs.eyeOff;
  static const power = Glyph([
    GlyphArc(
      12,
      12.8,
      7.7,
      -math.pi * 0.3,
      math.pi * 1.6,
      role: GlyphRole.line,
    ),
    GlyphPolyline([
      GlyphVertex(12, 3.5),
      GlyphVertex(12, 11.5),
    ], role: GlyphRole.line),
  ]);
  static const chevronForward = Glyphs.chevronForward;
  static const more = Glyphs.more;
  static const search = Glyphs.search;
  static const sync = Glyph([
    GlyphArc(
      12,
      12,
      7.78,
      math.pi * 1.144,
      math.pi * 0.889,
      role: GlyphRole.line,
    ),
    GlyphPolyline([
      GlyphVertex(5, 5),
      GlyphVertex(5, 8.6, 0.4),
      GlyphVertex(8.6, 8.6),
    ], role: GlyphRole.line),
    GlyphArc(
      12,
      12,
      7.78,
      math.pi * 0.144,
      math.pi * 0.889,
      role: GlyphRole.line,
    ),
    GlyphPolyline([
      GlyphVertex(19, 19),
      GlyphVertex(19, 15.4, 0.4),
      GlyphVertex(15.4, 15.4),
    ], role: GlyphRole.line),
  ]);
  static const bolt = Glyph([
    GlyphPolyline([
      GlyphVertex(8.4, 2.8, 2),
      GlyphVertex(16.8, 2.8, 2),
      GlyphVertex(13.8, 9.4, 1.2),
      GlyphVertex(19.2, 9.4, 2.2),
      GlyphVertex(9.4, 21.2, 4.2),
      GlyphVertex(11, 13.6, 1.2),
      GlyphVertex(5.2, 13.6, 2.2),
    ], closed: true),
  ]);
  static const computer = Glyph([
    GlyphBox(3, 4, 21, 16.5, 2.5),
    GlyphPolyline([
      GlyphVertex(8.5, 20),
      GlyphVertex(15.5, 20),
    ], role: GlyphRole.line),
  ]);
  static const checkCircle = Glyph([
    GlyphCircle(12, 12, 8.8),
    GlyphPolyline([
      GlyphVertex(7.59, 12.3),
      GlyphVertex(10.49, 15.2),
      GlyphVertex(16.41, 8.79),
    ], role: GlyphRole.detail),
  ]);
  static const close = Glyphs.close;
  static const remove = Glyph([
    GlyphPolyline([
      GlyphVertex(5, 12),
      GlyphVertex(19, 12),
    ], role: GlyphRole.line),
  ]);
}
