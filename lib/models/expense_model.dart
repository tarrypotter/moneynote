import 'category_model.dart';

class ExpenseItem {
  final String name;
  final int price;
  final int quantity;

  ExpenseItem({required this.name, required this.price, this.quantity = 1});

  Map<String, dynamic> toMap() {
    return {'name': name, 'price': price, 'quantity': quantity};
  }

  factory ExpenseItem.fromMap(Map<String, dynamic> map) {
    return ExpenseItem(
      name: map['name'] ?? '',
      price: (map['price'] ?? 0).toInt(),
      quantity: (map['quantity'] ?? 1).toInt(),
    );
  }
}

class ExpenseModel {
  final String id;
  final String userId;
  final String storeName;
  final DateTime date;
  final int totalAmount;
  final List<ExpenseItem> items;
  final ExpenseCategory category;
  final String paymentMethod;
  final String? receiptImageUrl;
  final String? memo;
  final DateTime createdAt;
  final String type; // 'expense' or 'income'

  ExpenseModel({
    required this.id,
    required this.userId,
    required this.storeName,
    required this.date,
    required this.totalAmount,
    required this.items,
    required this.category,
    required this.paymentMethod,
    this.receiptImageUrl,
    this.memo,
    DateTime? createdAt,
    this.type = 'expense',
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'storeName': storeName,
      'date': date.toIso8601String(),
      'totalAmount': totalAmount,
      'items': items.map((item) => item.toMap()).toList(),
      'category': category.label,
      'paymentMethod': paymentMethod,
      'receiptImageUrl': receiptImageUrl,
      'memo': memo,
      'createdAt': createdAt.toIso8601String(),
      'type': type,
    };
  }

  factory ExpenseModel.fromMap(String id, Map<String, dynamic> map) {
    return ExpenseModel(
      id: id,
      userId: map['userId'] ?? '',
      storeName: map['storeName'] ?? '',
      date: DateTime.parse(map['date'] as String),
      totalAmount: (map['totalAmount'] ?? 0).toInt(),
      items: (map['items'] as List<dynamic>? ?? [])
          .map((item) => ExpenseItem.fromMap(item as Map<String, dynamic>))
          .toList(),
      category: ExpenseCategory.fromString(map['category'] ?? '기타'),
      paymentMethod: map['paymentMethod'] ?? '카드',
      receiptImageUrl: map['receiptImageUrl'],
      memo: map['memo'],
      createdAt: map['createdAt'] != null
          ? DateTime.parse(map['createdAt'] as String)
          : DateTime.now(),
      type: map['type'] ?? 'expense',
    );
  }

  ExpenseModel copyWith({
    String? id,
    String? userId,
    String? storeName,
    DateTime? date,
    int? totalAmount,
    List<ExpenseItem>? items,
    ExpenseCategory? category,
    String? paymentMethod,
    String? receiptImageUrl,
    String? memo,
    DateTime? createdAt,
    String? type,
  }) {
    return ExpenseModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      storeName: storeName ?? this.storeName,
      date: date ?? this.date,
      totalAmount: totalAmount ?? this.totalAmount,
      items: items ?? this.items,
      category: category ?? this.category,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      receiptImageUrl: receiptImageUrl ?? this.receiptImageUrl,
      memo: memo ?? this.memo,
      createdAt: createdAt ?? this.createdAt,
      type: type ?? this.type,
    );
  }
}
