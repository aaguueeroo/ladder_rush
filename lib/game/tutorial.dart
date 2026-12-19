import 'config.dart';

/// The move a tutorial step teaches.
enum TutorialMove { lane, jump, duck, none }

/// The five steps of the first climb, in order.
enum TutorialStep {
  switchLadders(TutorialMove.lane),
  jumpGap(TutorialMove.jump),
  duckPigeon(TutorialMove.duck),
  dodgePot(TutorialMove.lane),
  coins(TutorialMove.none);

  const TutorialStep(this.move);

  final TutorialMove move;
}

enum TutorialPhase {
  /// The step's row is far away: no prompt.
  waiting,

  /// The row is coming: the prompt shows.
  coming,

  /// The hazard is close and the move hasn't happened: slow motion.
  slow,

  /// The right move was made: "Nice!" for [kTutorialNiceTime].
  correct,
}

/// What the tutorial shows now.
class TutorialPrompt {
  const TutorialPrompt(this.step, this.phase);

  final TutorialStep step;
  final TutorialPhase phase;

  @override
  bool operator ==(Object other) =>
      other is TutorialPrompt && other.step == step && other.phase == phase;

  @override
  int get hashCode => Object.hash(step, phase);
}

enum MoveResult { correct, wrong, ignored }

/// The first-run tutorial as a state machine. Pure: the game tells it how
/// far the current step's hazard is and which moves happen.
class Tutorial {
  int _step = 0;
  TutorialPhase _phase = TutorialPhase.waiting;
  bool _moveDone = false;
  double _niceLeft = 0;

  bool get finished => _step >= TutorialStep.values.length;

  /// The step being taught; null once finished.
  TutorialStep? get step => finished ? null : TutorialStep.values[_step];

  TutorialPhase get phase => _phase;

  bool get wantsSlowMotion => _phase == TutorialPhase.slow;

  /// The prompt to show, or null when hidden.
  TutorialPrompt? get prompt {
    final s = step;
    if (s == null || _phase == TutorialPhase.waiting) return null;
    return TutorialPrompt(s, _phase);
  }

  /// [distanceAbove]: how far (design units) the step's hazard is above
  /// the climber; [passed]: it is behind them, so the next step starts.
  void update(
    double dt, {
    required double distanceAbove,
    required bool passed,
  }) {
    final s = step;
    if (s == null) return;
    if (passed) {
      _step++;
      _moveDone = false;
      _niceLeft = 0;
      _phase = TutorialPhase.waiting;
      return;
    }
    if (_niceLeft > 0) {
      _niceLeft -= dt;
      if (_niceLeft <= 0) _phase = TutorialPhase.waiting;
      return;
    }
    if (_moveDone) return;
    if (s.move != TutorialMove.none &&
        distanceAbove < kTutorialSlowFloors * kFloorHeight) {
      _phase = TutorialPhase.slow;
    } else if (distanceAbove <= kTutorialPromptFloors * kFloorHeight) {
      _phase = TutorialPhase.coming;
    } else {
      _phase = TutorialPhase.waiting;
    }
  }

  /// A move by the player. [counts] is false when the move can't help yet
  /// (the pot isn't thrown), so it is neither right nor wrong.
  MoveResult onMove(TutorialMove move, {bool counts = true}) {
    final s = step;
    if (s == null ||
        _moveDone ||
        s.move == TutorialMove.none ||
        _phase == TutorialPhase.waiting) {
      return MoveResult.ignored;
    }
    if (move != s.move) return MoveResult.wrong;
    if (!counts) return MoveResult.ignored;
    _moveDone = true;
    _phase = TutorialPhase.correct;
    _niceLeft = kTutorialNiceTime;
    return MoveResult.correct;
  }
}
