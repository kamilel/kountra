/// Lithuanian has three plural forms:
///   one:  1, 21, 31 ...        (vienetas, diena)
///   few:  2-9, 22-29 ...       (vienetai, dienos)
///   many: 0, 10-20, 30 ...     (vienetų, dienų)
String ltPlural(int n, {required String one, required String few, required String many}) {
  final lastDigit = n.abs() % 10;
  final lastTwo = n.abs() % 100;
  final isTeen = lastTwo >= 11 && lastTwo <= 19;

  if (lastDigit == 1 && !isTeen) return one;
  if (lastDigit >= 2 && !isTeen) return few;
  return many;
}

/// English: 1 unit, 2 units.
String enPlural(int n, {required String one, required String other}) => n.abs() == 1 ? one : other;
