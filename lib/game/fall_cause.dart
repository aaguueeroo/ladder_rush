/// What ended a climb. The name is stored in the stats: never rename one.
enum FallCause {
  shutters('Smacked by open shutters'),
  acUnit('Head-first into an air conditioner'),
  balcony('Crashed into a balcony'),
  gap('Missed the rungs and slipped'),
  pot('Bonked by a flower pot'),
  pigeon('Ambushed by a pigeon');

  const FallCause(this.message);

  /// Shown on the game-over screen.
  final String message;
}
