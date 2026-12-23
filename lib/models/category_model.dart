import 'package:flutter/material.dart';

enum ExpenseCategory {
  food('식비', '🍚', Color(0xFFFF6B6B)),
  transport('교통', '🚌', Color(0xFF4ECDC4)),
  shopping('쇼핑', '🛍️', Color(0xFFFFE66D)),
  medical('의료', '💊', Color(0xFF95E1D3)),
  culture('문화', '🎬', Color(0xFFA8E6CF)),
  housing('주거', '🏠', Color(0xFFDDA0DD)),
  education('교육', '📚', Color(0xFF87CEEB)),
  other('기타지출', '❓', Color(0xFFB0BEC5)),
  
  // Income categories
  salary('급여', '💰', Color(0xFF4CAF50)),
  allowance('용돈', '💵', Color(0xFF8BC34A)),
  incomeOther('기타수입', '🪙', Color(0xFFCDDC39));

  final String label;
  final String emoji;
  final Color color;

  const ExpenseCategory(this.label, this.emoji, this.color);

  bool get isIncome =>
      this == ExpenseCategory.salary ||
      this == ExpenseCategory.allowance ||
      this == ExpenseCategory.incomeOther;

  static ExpenseCategory fromString(String value) {
    return ExpenseCategory.values.firstWhere(
      (e) => e.label == value || e.name == value,
      orElse: () => ExpenseCategory.other,
    );
  }

  IconData get icon {
    switch (this) {
      case ExpenseCategory.food:
        return Icons.restaurant;
      case ExpenseCategory.transport:
        return Icons.directions_bus;
      case ExpenseCategory.shopping:
        return Icons.shopping_bag;
      case ExpenseCategory.medical:
        return Icons.local_hospital;
      case ExpenseCategory.culture:
        return Icons.movie;
      case ExpenseCategory.housing:
        return Icons.home;
      case ExpenseCategory.education:
        return Icons.school;
      case ExpenseCategory.salary:
      case ExpenseCategory.allowance:
      case ExpenseCategory.incomeOther:
        return Icons.attach_money;
      case ExpenseCategory.other:
        return Icons.help_outline;
    }
  }
}
