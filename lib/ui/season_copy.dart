import 'package:flutter/material.dart';

import '../game/buildings.dart';
import '../game/palette.dart';

/// A season's name, icon and colours in the UI (buildings-and-stages
/// spec, Season identity): the map's chip, the teaser, the Buildings
/// trophies and the stage badges.
({String name, IconData icon, Color chip, Color badge}) seasonLook(Season s) =>
    switch (s) {
      Season.summer => (
        name: 'Summer',
        icon: Icons.wb_sunny_rounded,
        chip: Palette.seasonSummer,
        badge: Palette.uiGold,
      ),
      Season.autumn => (
        name: 'Autumn',
        icon: Icons.eco_rounded,
        chip: Palette.seasonAutumn,
        badge: Palette.leafOrange,
      ),
      Season.winter => (
        name: 'Winter',
        icon: Icons.ac_unit_rounded,
        chip: Palette.seasonWinter,
        badge: Palette.snowBlue,
      ),
      Season.rainyNight => (
        name: 'Rainy night',
        icon: Icons.umbrella_rounded,
        chip: Palette.seasonRain,
        badge: Palette.rainIndigo,
      ),
    };

/// "Stage 2 · Autumn".
String stageLine(int stage) =>
    'Stage $stage · ${seasonLook(Season.of(stage)).name}';

/// "Stage 2, Autumn", for the screen reader.
String stageSpoken(int stage) =>
    'Stage $stage, ${seasonLook(Season.of(stage)).name}';
