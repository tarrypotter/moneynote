import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/category_model.dart';
import '../models/expense_model.dart';
import '../models/recurring_model.dart';
import '../services/local_store.dart';

/// 예산, 반복 내역, 금액 가리기, 마지막 백업일.
class BookProvider extends ChangeNotifier {
  final LocalStore _store = LocalStore.instance;
  static const _hideKey = 'hide_amounts';
  static const _backupKey = 'last_backup';

  int budget = 0;
  Map<ExpenseCategory, int> categoryBudgets = {};
  List<RecurringModel> recurring = [];
  bool hide = false;
  DateTime? lastBackup;

  Future<void> load() async {
    final b = await _store.getBudget();
    budget = ((b['total'] ?? 0) as num).toInt();
    categoryBudgets = {
      for (final e in ((b['categories'] as Map?) ?? {}).entries)
        if (((e.value ?? 0) as num) > 0)
          ExpenseCategory.fromString('${e.key}'): (e.value as num).toInt(),
    };
    recurring = await _store.getRecurring()
      ..sort((a, b) => a.day.compareTo(b.day));
    final prefs = await SharedPreferences.getInstance();
    hide = prefs.getBool(_hideKey) ?? false;
    lastBackup = DateTime.tryParse(prefs.getString(_backupKey) ?? '');
    notifyListeners();
  }

  /// 날짜가 된 반복 내역을 적고, 적은 것을 돌려준다.
  Future<List<ExpenseModel>> recordDue([DateTime? now]) async {
    final today = now ?? DateTime.now();
    final made = <ExpenseModel>[];
    for (final r in List.of(recurring)) {
      final days = r.dueDates(today);
      if (days.isEmpty) continue;
      for (final d in days) {
        final e = r.toExpense(d);
        await _store.addExpense(e);
        made.add(e);
      }
      await _store.saveRecurring(
        r.copyWith(last: RecurringModel.monthKey(days.last)),
      );
    }
    if (made.isNotEmpty) await load();
    return made;
  }

  Future<void> saveBudget(int total, Map<ExpenseCategory, int> cats) async {
    await _store.saveBudget({
      'total': total,
      'categories': {
        for (final e in cats.entries)
          if (e.value > 0) e.key.label: e.value,
      },
    });
    await load();
  }

  Future<void> saveRecurring(RecurringModel r) async {
    await _store.saveRecurring(r);
    await load();
  }

  Future<void> deleteRecurring(RecurringModel r) async {
    await _store.deleteRecurring(r);
    await load();
  }

  Future<void> toggleHide() async {
    hide = !hide;
    notifyListeners();
    (await SharedPreferences.getInstance()).setBool(_hideKey, hide);
  }

  Future<void> markBackup() async {
    lastBackup = DateTime.now();
    notifyListeners();
    (await SharedPreferences.getInstance()).setString(
      _backupKey,
      lastBackup!.toIso8601String(),
    );
  }
}
