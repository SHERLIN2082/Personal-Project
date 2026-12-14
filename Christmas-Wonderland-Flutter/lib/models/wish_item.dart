/// How much someone wants a product on their Dream Gifts list.
enum WishPriority {
  must('MUST', 'Must have', '⭐'),
  love('LOVE', 'Would love', '💖'),
  nice('NICE', 'Nice to have', '🙂');

  final String code;
  final String label;
  final String emoji;
  const WishPriority(this.code, this.label, this.emoji);

  static WishPriority? fromCode(String? code) {
    for (final p in values) {
      if (p.code == code) return p;
    }
    return null;
  }
}

/// One line of a product's specification, e.g. Size: M.
class WishSpec {
  final String label;
  final String value;
  const WishSpec(this.label, this.value);

  Map<String, dynamic> toJson() => {'label': label, 'value': value};
}

/// A product on someone's Dream Gifts list.
class WishItem {
  final String title;
  final String brand;
  final List<WishSpec> specs;
  final int quantity;
  final String budget;
  final WishPriority? priority;
  final String link;
  final String notes;

  const WishItem({
    required this.title,
    this.brand = '',
    this.specs = const [],
    this.quantity = 1,
    this.budget = '',
    this.priority,
    this.link = '',
    this.notes = '',
  });

  factory WishItem.fromJson(Map<String, dynamic> m) {
    String s(String k) => (m[k] ?? '').toString().trim();
    return WishItem(
      title: s('title'),
      brand: s('brand'),
      specs: [
        for (final e in (m['specs'] as List<dynamic>? ?? const []))
          if (e is Map)
            WishSpec((e['label'] ?? '').toString(), (e['value'] ?? '').toString()),
      ],
      quantity: (m['quantity'] as num?)?.toInt() ?? 1,
      budget: s('budget'),
      priority: WishPriority.fromCode(m['priority'] as String?),
      link: s('link'),
      notes: s('notes'),
    );
  }

  Map<String, dynamic> toJson() => {
        'title': title,
        if (brand.isNotEmpty) 'brand': brand,
        if (specs.isNotEmpty) 'specs': [for (final s in specs) s.toJson()],
        if (quantity > 1) 'quantity': quantity,
        if (budget.isNotEmpty) 'budget': budget,
        if (priority != null) 'priority': priority!.code,
        if (link.isNotEmpty) 'link': link,
        if (notes.isNotEmpty) 'notes': notes,
      };
}
