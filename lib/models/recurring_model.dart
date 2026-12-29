import 'category_model.dart';
import 'expense_model.dart';

/// 매달 같은 날 저절로 적히는 내역 (월세, 통신비, 월급).
class RecurringModel {
  final String id;
  final String name;
  final int amount;
  final ExpenseCategory category;
  final String paymentMethod;
  final int day; // 1~31, 없는 날이면 그 달 마지막 날
  final bool active;

  /// 마지막으로 적은 달. 'yyyy-MM'
  final String last;

  const RecurringModel({
    required this.id,
    required this.name,
    required this.amount,
    required this.category,
    required this.paymentMethod,
    required this.day,
    required this.last,
    this.active = true,
  });

  bool get isIncome => category.isIncome;

  static String monthKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}';

  /// 새로 만들 때의 [last]. 이번 달 날짜가 지났거나 이미 적었으면 다음 달부터 적는다.
  static String startAfter(int day, DateTime now, {DateTime? written}) {
    final end = DateTime(now.year, now.month + 1, 0).day;
    final passed = now.day > (day > end ? end : day);
    final prev = monthKey(DateTime(now.year, now.month - 1));
    final key = passed ? monthKey(now) : prev;
    if (written == null) return key;
    final w = monthKey(written);
    return w.compareTo(key) > 0 ? w : key;
  }

  DateTime dateIn(int year, int month) {
    final end = DateTime(year, month + 1, 0).day;
    return DateTime(year, month, day > end ? end : day);
  }

  /// [today]까지 와 있는데 아직 적지 않은 날짜들.
  List<DateTime> dueDates(DateTime today) {
    if (!active) return const [];
    final p = last.split('-').map(int.parse).toList();
    final end = DateTime(today.year, today.month, today.day);
    final out = <DateTime>[];
    for (
      var m = DateTime(p[0], p[1] + 1);
      !m.isAfter(end) && out.length < 24;
      m = DateTime(m.year, m.month + 1)
    ) {
      final d = dateIn(m.year, m.month);
      if (!d.isAfter(end)) out.add(d);
    }
    return out;
  }

  /// 다음에 적힐 날.
  DateTime next(DateTime today) {
    final p = last.split('-').map(int.parse).toList();
    var m = DateTime(p[0], p[1] + 1);
    final now = DateTime(today.year, today.month);
    if (m.isBefore(now)) m = now;
    return dateIn(m.year, m.month);
  }

  /// 같은 달을 두 번 적지 않도록 기록 이름을 정해 둔다.
  String recordId(DateTime d) => 'rec_${id}_${monthKey(d)}';

  ExpenseModel toExpense(DateTime date) => ExpenseModel(
    id: recordId(date),
    userId: 'local',
    storeName: name,
    date: date,
    totalAmount: amount,
    items: const [],
    category: category,
    paymentMethod: paymentMethod,
    type: isIncome ? 'income' : 'expense',
  );

  RecurringModel copyWith({
    String? id,
    String? name,
    int? amount,
    ExpenseCategory? category,
    String? paymentMethod,
    int? day,
    bool? active,
    String? last,
  }) => RecurringModel(
    id: id ?? this.id,
    name: name ?? this.name,
    amount: amount ?? this.amount,
    category: category ?? this.category,
    paymentMethod: paymentMethod ?? this.paymentMethod,
    day: day ?? this.day,
    active: active ?? this.active,
    last: last ?? this.last,
  );

  Map<String, dynamic> toMap() => {
    'name': name,
    'amount': amount,
    'category': category.label,
    'paymentMethod': paymentMethod,
    'day': day,
    'active': active,
    'last': last,
  };

  factory RecurringModel.fromMap(String id, Map<String, dynamic> m) {
    final last = m['last'];
    return RecurringModel(
      id: id,
      name: '${m['name'] ?? ''}',
      amount: ((m['amount'] ?? 0) as num).toInt(),
      category: ExpenseCategory.fromString('${m['category'] ?? ''}'),
      paymentMethod: '${m['paymentMethod'] ?? '카드'}',
      day: ((m['day'] ?? 1) as num).toInt().clamp(1, 31),
      active: m['active'] != false,
      last: last is String && RegExp(r'^\d{4}-\d{2}$').hasMatch(last)
          ? last
          : monthKey(DateTime.now()),
    );
  }
}
