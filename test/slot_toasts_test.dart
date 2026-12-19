import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parkour_rush/game/game_events.dart';
import 'package:parkour_rush/game/missions.dart';
import 'package:parkour_rush/game/zone_hazards.dart';
import 'package:parkour_rush/ui/slot_toasts.dart';

void main() {
  testWidgets('a hint cuts short a toast still sliding in', (tester) async {
    final events = StreamController<GameEvent>.broadcast();
    addTearDown(events.close);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: SlotToasts(events: events.stream)),
      ),
    );

    events.add(
      const MissionCompleted(Mission(type: MissionType.height, goal: 200)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    expect(find.text('Mission complete!'), findsOneWidget);
    expect(find.text('POWER LINE'), findsNothing);

    // Mid slide-in: the hint must not wait for the toast's whole hold.
    var passed = false;
    events.add(HazardHintShown(ZoneHazard.powerLine, () => passed));
    await tester.pump();
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('POWER LINE'), findsOneWidget);
    expect(find.text('Mission complete!'), findsNothing);

    passed = true;
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    expect(find.text('POWER LINE'), findsNothing);
  });
}
