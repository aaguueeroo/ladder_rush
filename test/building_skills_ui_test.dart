import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart';
import 'package:parkour_rush/game/config.dart';
import 'package:parkour_rush/game/fall_cause.dart';
import 'package:parkour_rush/game/skills.dart';
import 'package:parkour_rush/ui/skill_copy.dart';

import 'helpers/app_harness.dart';
import 'helpers/game_harness.dart';
import 'helpers/ui_steps.dart';

void main() {
  testWidgets('a level bought on the menu shows in the shop too; short, '
      'nothing is bought and a toast says how many coins are missing', (
    tester,
  ) async {
    // On the Apartment Block (index 1): Stamina's first level costs
    // skillPrice(0, 1).
    final first = skillPrice(0, 1)!;
    final progress = fakeProgress(
      settledProgress(coins: first, buildingsCleared: 1),
    );
    await pumpApp(tester, progress: progress, size: const Size(375, 667));
    await wait(tester);

    await tapLabel(tester, RegExp('^Stamina, level 0 of 10, next 79 percent'));
    await wait(tester, 400);
    expect(progress.value.skills[Skill.stamina], 1);
    expect(progress.value.coins, 0);
    expect(find.bySemanticsLabel(RegExp('^Stamina, level 1 of 10')), findsOne);

    // No coins left: the tile stays, nothing is bought.
    await tapLabel(tester, RegExp('^Strength, level 0 of 10, .*dimmed'));
    await wait(tester, 100);
    expect(progress.value.skills[Skill.strength], 0);
    expect(find.text(needMore(skillPrice(0, 1)!)), findsOne);
    await wait(tester, 3000);

    await tapLabel(tester, 'Shop');
    await wait(tester, 400);
    // The shop opens on SKILLS, with the same level.
    expect(
      find.text(
        'For the Apartment Block. They start again on the next '
        'one.',
      ),
      findsOne,
    );
    // Its card says what level 2 gives (only the cards say it).
    expect(find.text(skillStepLine(Skill.stamina, 1)), findsOne);
  });

  for (final maxed in [false, true]) {
    testWidgets('game over points at Stamina after a crash'
        '${maxed ? ', at nothing when Stamina is maxed' : ''}', (tester) async {
      final progress = fakeProgress(
        settledProgress(buildingsCleared: 1).copyWith(
          skills: SkillLevels({Skill.stamina: maxed ? kMaxSkillLevel : 0}),
        ),
      );
      final game = await pumpApp(tester, progress: progress);
      await climbAndFall(tester, game, 40);
      await wait(tester, 3000);
      final pointed = find.bySemanticsLabel(
        RegExp('^Stamina, .*, suggested for this fall'),
      );
      expect(pointed, maxed ? findsNothing : findsOne);
      expect(
        find.bySemanticsLabel(RegExp('suggested for this fall')),
        maxed ? findsNothing : findsOne,
      );
      if (maxed) {
        expect(
          find.bySemanticsLabel(
            'Stamina, level 10 of 10, 300 percent of the roof, maxed out',
          ),
          findsOne,
        );
      }
    });
  }

  test('the suggested skill follows the fall', () {
    expect(suggestedSkill(FallCause.tooFar), Skill.strength);
    expect(suggestedSkill(FallCause.pigeon), Skill.agility);
    expect(suggestedSkill(FallCause.grip), Skill.stamina);
    expect(suggestedSkill(FallCause.balcony), Skill.stamina);
  });

  test('next-level lines', () {
    expect(skillStepLine(Skill.stamina, 0), '55% → 79% of the roof');
    expect(skillStepLine(Skill.stamina, 9), '275% → 300% of the roof');
    expect(skillStepLine(Skill.strength, 2), 'Jump 1 → 2 floors');
    expect(skillStepLine(Skill.strength, 0), '2 floors at level 3');
    expect(skillStepLine(Skill.strength, 3), '3 floors at level 6');
    expect(skillStepLine(Skill.strength, 10), 'Jump 4 floors');
    expect(skillStepLine(Skill.agility, 0), 'Dodge 0% → 5%');
    expect(skillStepLine(Skill.income, 0), '×1 → ×1.1 coins');
    expect(skillStepLine(Skill.income, 10), '×2 coins');
    expect(
      skillSemantics(Skill.stamina, 3, 120, 200),
      'Stamina, level 3 of 10, next 153 percent of the roof, buy for 120 coins',
    );
  });
}
