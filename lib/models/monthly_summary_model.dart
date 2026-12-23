import 'category_model.dart';

class MonthlySummaryModel {
  final String id; // YYYY-MM format
  final String userId;
  final int totalAmount; // Total expense
  final int totalIncome; // Total income
  final Map<String, int> categoryTotals; // category label -> total amount
  final int transactionCount;
  final DateTime updatedAt;

  MonthlySummaryModel({
    required this.id,
    required this.userId,
    required this.totalAmount,
    this.totalIncome = 0,
    required this.categoryTotals,
    required this.transactionCount,
    DateTime? updatedAt,
  }) : updatedAt = updatedAt ?? DateTime.now();

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'totalAmount': totalAmount,
      'totalIncome': totalIncome,
      'categoryTotals': categoryTotals,
      'transactionCount': transactionCount,
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  factory MonthlySummaryModel.fromMap(String id, Map<String, dynamic> map) {
    return MonthlySummaryModel(
      id: id,
      userId: map['userId'] ?? '',
      totalAmount: (map['totalAmount'] ?? 0).toInt(),
      totalIncome: (map['totalIncome'] ?? 0).toInt(),
      categoryTotals: Map<String, int>.from(
        (map['categoryTotals'] as Map<String, dynamic>? ?? {}).map(
          (key, value) => MapEntry(key, (value as num).toInt()),
        ),
      ),
      transactionCount: (map['transactionCount'] ?? 0).toInt(),
      updatedAt: map['updatedAt'] != null
          ? DateTime.parse(map['updatedAt'] as String)
          : DateTime.now(),
    );
  }

  int getCategoryTotal(ExpenseCategory category) {
    return categoryTotals[category.label] ?? 0;
  }

  List<MapEntry<ExpenseCategory, int>> get sortedCategoryTotals {
    final entries = categoryTotals.entries
        .map((e) => MapEntry(ExpenseCategory.fromString(e.key), e.value))
        .where((e) => e.value > 0)
        .toList();
    entries.sort((a, b) => b.value.compareTo(a.value));
    return entries;
  }
}
