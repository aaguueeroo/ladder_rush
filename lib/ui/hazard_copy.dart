import 'package:flutter/material.dart';

import '../game/zone_hazards.dart';

/// The hint pill's texts for each zone hazard (zone-hazards spec, Copy).
({String name, String hint, String spoken, IconData glyph}) hazardHint(
  ZoneHazard h,
) => switch (h) {
  ZoneHazard.cradle => (
    name: 'WINDOW CRADLE',
    hint: 'It slides. Leap around it',
    spoken: 'Window cradle. It slides. Leap around it.',
    glyph: Icons.view_day_rounded,
  ),
  ZoneHazard.gust => (
    name: 'GUST',
    hint: 'Swipe into the wind to hold on',
    spoken: 'Gust. Swipe into the wind to hold on.',
    glyph: Icons.air_rounded,
  ),
  ZoneHazard.neonSign => (
    name: 'NEON SIGN',
    hint: "It only hurts when it's lit",
    spoken: "Neon sign. It only hurts when it's lit.",
    glyph: Icons.star_rounded,
  ),
  ZoneHazard.powerLine => (
    name: 'POWER LINE',
    hint: 'Swipe ↑ to jump it',
    spoken: 'Power line. Swipe up to jump it.',
    glyph: Icons.bolt_rounded,
  ),
  ZoneHazard.spaceJunk => (
    name: 'SPACE JUNK',
    hint: 'Watch the ring and leap aside',
    spoken: 'Space junk. Watch the ring and leap aside.',
    glyph: Icons.satellite_alt_rounded,
  ),
};
