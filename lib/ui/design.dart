import 'package:flutter/widgets.dart';

import '../services/feedback.dart';

/// Durations of the shared motion table (menu spec, Shared design system).
abstract final class Motion {
  static const press = Duration(milliseconds: 60);

  /// Colour, toggle and tab changes; also what every scale or slide
  /// becomes with reduce motion.
  static const small = Duration(milliseconds: 150);
  static const dialogIn = Duration(milliseconds: 280);
  static const dialogOut = Duration(milliseconds: 150);
  static const stagger = Duration(milliseconds: 60);
  static const countUp = Duration(milliseconds: 600);
  static const barFill = Duration(milliseconds: 400);
  static const pulse = Duration(milliseconds: 1200);
}

/// The largest text scale the HUD and in-run overlays follow.
const double kHudMaxTextScale = 1.3;

/// The largest text scale menus, panels and dialogs follow.
const double kPanelMaxTextScale = 1.6;

/// True when the player's reduce-motion setting or the system's is on.
/// The app merges the setting into [MediaQueryData.disableAnimations].
bool reduceMotionOf(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context);

/// Gives shared widgets (toggles, coin flights) the game's sounds and
/// haptics, so every one of them goes through [GameFeedback].
class FeedbackScope extends InheritedWidget {
  const FeedbackScope({
    super.key,
    required this.feedback,
    required super.child,
  });

  final GameFeedback feedback;

  static GameFeedback? of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<FeedbackScope>()?.feedback;

  @override
  bool updateShouldNotify(FeedbackScope old) => old.feedback != feedback;
}
