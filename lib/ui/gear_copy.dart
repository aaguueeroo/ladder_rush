import 'package:flutter/material.dart';

import '../game/config.dart';
import '../game/palette.dart';
import '../game/shop.dart';

/// A gear's name, icon and tint (shop spec, GEAR tab), shared by its
/// shop card and the stage reward card.
({String name, IconData icon, Color tint}) gearLook(Gear g) => switch (g) {
  Gear.rocket => (
    name: 'Rocket',
    icon: Icons.rocket_launch_rounded,
    tint: Palette.flame.withValues(alpha: 0.25),
  ),
  Gear.spareHelmet => (
    name: 'Spare helmet',
    icon: Icons.shield_rounded,
    tint: Palette.helmet.withValues(alpha: 0.25),
  ),
  Gear.glider => (
    name: 'Glider',
    icon: Icons.paragliding_rounded,
    tint: Palette.skyDayTop.withValues(alpha: 0.25),
  ),
};

/// A gear's line on its shop card; the Glider's changes at level 2.
String gearLine(Gear g, {int gliderLevel = 1}) => switch (g) {
  Gear.rocket => 'Coins charge it, then it blasts you up the wall.',
  Gear.spareHelmet => 'Start every climb with a helmet on.',
  Gear.glider when gliderLevel >= kGliderMaxLevel =>
    'A hit sends you gliding back to the wall, twice a climb.',
  Gear.glider => 'Once a climb, a hit sends you gliding back to the wall.',
};

/// The stage reward card's line for a gear (buildings-and-stages spec).
String gearRewardLine(Gear g) => switch (g) {
  Gear.rocket => 'Coins charge it, then it blasts you up the wall.',
  Gear.spareHelmet => 'Every climb now starts with a helmet on.',
  Gear.glider => 'Once a climb, a hit sends you gliding back to the wall.',
};
