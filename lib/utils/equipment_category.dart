import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

/// Ikon kategori perlengkapan, memetakan nama kategori dari database.
IconData equipmentCategoryIcon(String category) {
  final value = category.toLowerCase();
  if (value.contains('tenda') || value.contains('tent')) {
    return LucideIcons.tent;
  }
  if (value.contains('carrier') ||
      value.contains('tas') ||
      value.contains('backpack')) {
    return LucideIcons.backpack;
  }
  if (value.contains('sleeping') || value.contains('tidur')) {
    return LucideIcons.moon;
  }
  if (value.contains('jaket') ||
      value.contains('baju') ||
      value.contains('pakaian')) {
    return LucideIcons.shirt;
  }
  if (value.contains('masak') ||
      value.contains('kompor') ||
      value.contains('makan')) {
    return LucideIcons.utensils;
  }
  if (value.contains('lampu') || value.contains('penerang')) {
    return LucideIcons.flame;
  }
  return LucideIcons.package;
}
