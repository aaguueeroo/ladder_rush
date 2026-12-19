/// What ended a climb. The name is stored in the stats: never rename one.
enum FallCause {
  shutters('Smacked by open shutters'),
  acUnit('Head-first into an air conditioner'),
  balcony('Crashed into a balcony'),
  gap('Ran out of windows and slipped'),
  pot('Bonked by a flower pot'),
  pigeon('Ambushed by a pigeon'),
  cradle('Scooped up by a window cradle'),

  /// Any hit within `kGustBlameTime` of a gust's push: the wind put the
  /// climber there.
  gust('Blown off course'),
  neonSign('Zapped by a neon sign'),
  powerLine('Caught on a power line'),
  spaceJunk('Clonked by space junk'),

  /// The grip bar ran out (Stamina).
  grip('Ran out of grip'),

  /// A jump at a long gap the climber's Strength can't clear.
  tooFar('A jump too far, for now');

  const FallCause(this.message);

  /// Shown on the game-over screen.
  final String message;
}
