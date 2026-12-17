/// Units a product is counted in. [code] is what the backend stores
/// (`unitOfMeasure`, default `EA`); the labels are ours.
enum UnitOfMeasure {
  each('EA', 'Each', 'حبة'),
  box('BOX', 'Box', 'كرتون'),
  bag('BAG', 'Bag', 'كيس'),
  kilogram('KG', 'kg', 'كجم'),
  ton('TON', 'Ton', 'طن'),
  metre('M', 'm', 'متر'),
  squareMetre('M2', 'm²', 'م²'),
  cubicMetre('M3', 'm³', 'م³'),
  litre('L', 'L', 'لتر'),
  hour('HR', 'Hour', 'ساعة'),
  day('DAY', 'Day', 'يوم');

  const UnitOfMeasure(this.code, this.labelEn, this.labelAr);

  final String code;
  final String labelEn;
  final String labelAr;

  String label(bool isArabic) => isArabic ? labelAr : labelEn;

  static UnitOfMeasure? tryFromCode(String? raw) {
    final code = raw?.trim().toUpperCase();
    for (final unit in values) {
      if (unit.code == code) return unit;
    }
    return null;
  }

  /// A label for any code: ours when we know it, the code itself otherwise.
  static String labelFor(String? code, bool isArabic) {
    final known = tryFromCode(code);
    if (known != null) return known.label(isArabic);
    final raw = code?.trim() ?? '';
    return raw.isEmpty ? UnitOfMeasure.each.label(isArabic) : raw;
  }
}
