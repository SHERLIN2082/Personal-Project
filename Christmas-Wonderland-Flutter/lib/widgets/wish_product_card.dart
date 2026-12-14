import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/wish_item.dart';
import '../theme/design_tokens.dart';
import 'festive.dart';

Color wishPriorityColor(WishPriority? p) => switch (p) {
      WishPriority.must => DesignTokens.warmGold,
      WishPriority.love => const Color(0xFFFF80AB),
      WishPriority.nice => DesignTokens.ice,
      null => Colors.white38,
    };

/// A product on a Dream Gifts list: name, brand, a spec sheet, and how to
/// buy it. Used both on your own list and on your Secret Santa child's.
class WishProductCard extends StatelessWidget {
  final WishItem item;
  final int index;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;

  const WishProductCard({
    super.key,
    required this.item,
    required this.index,
    this.onTap,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final accent = wishPriorityColor(item.priority);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: FrostedCard(
        blur: false,
        accent: item.priority == null ? null : accent,
        padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: accent.withValues(alpha: 0.16),
                    border: Border.all(color: accent.withValues(alpha: 0.6)),
                  ),
                  child: Text('${index + 1}',
                      style: TextStyle(fontWeight: FontWeight.w800, color: accent, fontSize: 13)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
                      if (item.brand.isNotEmpty)
                        Text(item.brand,
                            style: const TextStyle(color: DesignTokens.mutedText, fontSize: 12.5)),
                    ],
                  ),
                ),
                if (onDelete != null)
                  IconButton(
                    tooltip: 'Remove',
                    visualDensity: VisualDensity.compact,
                    onPressed: onDelete,
                    icon: const Icon(Icons.delete_outline_rounded, color: Colors.white54, size: 20),
                  )
                else
                  const SizedBox(width: 8),
              ],
            ),
            if (item.priority != null || item.quantity > 1 || item.budget.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  if (item.priority != null)
                    Tag('${item.priority!.emoji} ${item.priority!.label}', color: accent),
                  if (item.quantity > 1) Tag('× ${item.quantity}', color: Colors.white70),
                  if (item.budget.isNotEmpty)
                    Tag(item.budget, color: DesignTokens.mint, icon: Icons.sell_rounded),
                ],
              ),
            ],
            if (item.specs.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                margin: const EdgeInsets.only(right: 8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white12),
                ),
                child: Column(
                  children: [
                    for (var i = 0; i < item.specs.length; i++)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                        decoration: BoxDecoration(
                          border: i == 0 ? null : const Border(top: BorderSide(color: Colors.white10)),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 92,
                              child: Text(
                                item.specs[i].label.isEmpty ? 'Spec' : item.specs[i].label,
                                style: const TextStyle(color: DesignTokens.mutedText, fontSize: 12.5),
                              ),
                            ),
                            Expanded(
                              child: Text(item.specs[i].value,
                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
            if (item.notes.isNotEmpty) ...[
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Text(item.notes,
                    style: const TextStyle(color: DesignTokens.mutedText, fontSize: 12.5, height: 1.35)),
              ),
            ],
            if (item.link.isNotEmpty)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  Clipboard.setData(ClipboardData(text: item.link));
                  showFestiveSnack(context, 'Product link copied to clipboard');
                },
                child: Padding(
                  padding: const EdgeInsets.only(top: 8, right: 8),
                  child: Row(
                    children: [
                      const Icon(Icons.link_rounded, size: 16, color: DesignTokens.ice),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          item.link,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: DesignTokens.ice, fontSize: 12.5),
                        ),
                      ),
                      const Icon(Icons.copy_rounded, size: 14, color: Colors.white54),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
