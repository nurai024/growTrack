import 'package:flutter/material.dart';

/// The four productivity levels from the specification.
///
/// Boundaries are half-open ranges so every percentage belongs to exactly one
/// level: `[0,30)  [30,60)  [60,80)  [80,100]`.
@immutable
class ProductivityLevel {
  const ProductivityLevel({
    required this.index,
    required this.label,
    required this.emoji,
    required this.minInclusive,
    required this.maxExclusive,
    required this.description,
    required this.color,
  });

  final int index;
  final String label;
  final String emoji;
  final double minInclusive;

  /// Exclusive upper bound; the highest level treats 100 as inclusive.
  final double maxExclusive;
  final String description;
  final Color color;

  String get rangeLabel {
    final upper = maxExclusive > 100 ? 100 : maxExclusive.toInt();
    return '${minInclusive.toInt()}–$upper%';
  }

  static const lazy = ProductivityLevel(
    index: 0,
    label: 'Gentle Start',
    emoji: '🌱',
    minInclusive: 0,
    maxExclusive: 30,
    description: 'A quieter day. One small task is a real win from here.',
    color: Color(0xFF8E9AAF),
  );

  static const improving = ProductivityLevel(
    index: 1,
    label: 'Building Momentum',
    emoji: '📈',
    minInclusive: 30,
    maxExclusive: 60,
    description: 'Momentum is building. Protect your focus blocks.',
    color: Color(0xFF4D7CFE),
  );

  static const productive = ProductivityLevel(
    index: 2,
    label: 'Strong Rhythm',
    emoji: '🚀',
    minInclusive: 60,
    maxExclusive: 80,
    description: 'A strong day. Keep the same routine tomorrow.',
    color: Color(0xFF8B5CF6),
  );

  static const beast = ProductivityLevel(
    index: 3,
    label: 'Peak Flow',
    emoji: '🔥',
    minInclusive: 80,
    maxExclusive: 101,
    description: 'Outstanding focus. Remember to recover as well.',
    color: Color(0xFFFF8A3D),
  );

  static const List<ProductivityLevel> all = [
    lazy,
    improving,
    productive,
    beast,
  ];

  /// Maps a percentage to its level. Values outside 0..100 are clamped.
  static ProductivityLevel forPercentage(double percentage) {
    final value = percentage.isNaN ? 0.0 : percentage.clamp(0, 100).toDouble();
    if (value >= beast.minInclusive) return beast;
    if (value >= productive.minInclusive) return productive;
    if (value >= improving.minInclusive) return improving;
    return lazy;
  }

  /// 0..1 position inside the level, used to draw progress within a band.
  double progressInside(double percentage) {
    final value = percentage.clamp(minInclusive, maxExclusive - 0.001);
    final span = maxExclusive - minInclusive;
    if (span <= 0) return 0;
    return ((value - minInclusive) / span).clamp(0, 1).toDouble();
  }
}
