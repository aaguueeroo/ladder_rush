/// [v] rounded to a number that reads well (a mission goal, a price): a
/// whole number under 10, to 5 under 100, to 10 under 1,000 and to 50
/// above.
int niceRound(double v) {
  if (v < 10) return v.round();
  final step = v < 100 ? 5 : (v < 1000 ? 10 : 50);
  return (v / step).round() * step;
}
