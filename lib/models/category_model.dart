import 'package:flutter/material.dart';

/// 분류. 기록에는 이름(label)이 저장되므로 이름은 바꾸지 않고 새 분류만 더한다.
enum ExpenseCategory {
  food('식비', Icons.restaurant_rounded, Color(0xFFDD6B35)),
  cafe('카페·간식', Icons.local_cafe_rounded, Color(0xFFA9714B)),
  transport('교통', Icons.directions_bus_rounded, Color(0xFF3B7DD0)),
  shopping('쇼핑', Icons.shopping_bag_rounded, Color(0xFFC79A1E)),
  living('생활', Icons.cleaning_services_rounded, Color(0xFF2F9C95)),
  housing('주거', Icons.home_rounded, Color(0xFF8262C6)),
  telecom('통신', Icons.phone_iphone_rounded, Color(0xFF5468C8)),
  subscription('구독', Icons.autorenew_rounded, Color(0xFFC2528D)),
  medical('의료', Icons.medical_services_rounded, Color(0xFFCF4F4B)),
  beauty('미용', Icons.content_cut_rounded, Color(0xFFD07AA8)),
  culture('문화', Icons.movie_rounded, Color(0xFF5E9A3A)),
  travel('여행', Icons.flight_takeoff_rounded, Color(0xFF2E93B8)),
  education('교육', Icons.school_rounded, Color(0xFF4F7F6B)),
  gift('경조사·선물', Icons.card_giftcard_rounded, Color(0xFFB0563C)),
  other('기타지출', Icons.more_horiz_rounded, Color(0xFF7C7788)),

  salary('급여', Icons.work_rounded, Color(0xFF1F7F57)),
  partTime('알바', Icons.schedule_rounded, Color(0xFF3B8F6E)),
  allowance('용돈', Icons.savings_rounded, Color(0xFF6B9A36)),
  refund('환급·이자', Icons.replay_rounded, Color(0xFF2F8E9C)),
  incomeOther('기타수입', Icons.add_card_rounded, Color(0xFF7C7788));

  final String label;
  final IconData icon;
  final Color color;

  const ExpenseCategory(this.label, this.icon, this.color);

  bool get isIncome => index >= ExpenseCategory.salary.index;

  static List<ExpenseCategory> of({required bool income}) =>
      values.where((c) => c.isIncome == income).toList();

  static ExpenseCategory fromString(String value) =>
      ExpenseCategory.values.firstWhere(
        (e) => e.label == value || e.name == value,
        orElse: () => ExpenseCategory.other,
      );
}
