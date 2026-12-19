/// Reads one stored JSON value with a type check, so a wrongly typed field
/// falls back to its default instead of throwing away everything else.
///
/// Numbers are accepted as ints when they are whole (JSON written by other
/// tools may store 3 as 3.0).
int? jsonInt(Object? v) => switch (v) {
  int() => v,
  double() when v.isFinite && v == v.roundToDouble() => v.toInt(),
  _ => null,
};

bool? jsonBool(Object? v) => v is bool ? v : null;

String? jsonString(Object? v) => v is String ? v : null;
