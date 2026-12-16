/// A product type with its global pay rate.
class Product {
  const Product({
    required this.id,
    required this.name,
    required this.rateCents,
    this.archived = false,
  });

  final String id;
  final String name;

  /// Pay per unit, in whole euro cents (0.12 € = 12).
  /// Whole numbers avoid rounding errors (0.1 + 0.2 != 0.3 with decimals).
  final int rateCents;

  /// Products are archived, never deleted, because old entries refer to them.
  final bool archived;

  Product copyWith({String? name, int? rateCents, bool? archived}) => Product(
        id: id,
        name: name ?? this.name,
        rateCents: rateCents ?? this.rateCents,
        archived: archived ?? this.archived,
      );
}

/// A product's rate from a given date. The history shows the rate-snapshot
/// idea: entries keep the rate that was valid when they were logged.
class RateChange {
  const RateChange({required this.rateCents, required this.from});

  final int rateCents;
  final DateTime from;
}
