import 'dart:async';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../models/category_model.dart';
import '../models/expense_model.dart';
import '../models/monthly_summary_model.dart';
import '../services/local_store.dart';
import '../services/receipt_ocr_service.dart';

/// 전에 적은 곳. 다음에 적을 때 이름, 분류, 금액을 채워 준다.
class PlaceHint {
  final String name;
  final ExpenseCategory category;
  final int amount;
  final String paymentMethod;
  final int count;
  const PlaceHint(
    this.name,
    this.category,
    this.amount,
    this.paymentMethod,
    this.count,
  );
}

class ExpenseProvider extends ChangeNotifier {
  final LocalStore _store = LocalStore.instance;
  final ReceiptOcrService _ocrService = ReceiptOcrService();

  List<ExpenseModel> _all = [];
  Map<String, List<ExpenseModel>> _byMonth = {};
  DateTime _selectedMonth = _monthOf(DateTime.now());
  bool _loaded = false;
  bool _isLoading = false;
  bool _isScanning = false;
  String? _error;
  ExpenseModel? _scannedExpense;
  List<ExpenseModel> _scannedExpenses = [];
  StreamSubscription? _expenseSub;

  static DateTime _monthOf(DateTime d) => DateTime(d.year, d.month);
  static String _key(DateTime d) => '${d.year}-${d.month}';

  List<ExpenseModel> get all => _all;
  List<ExpenseModel> get expenses => inMonth(_selectedMonth);
  DateTime get selectedMonth => _selectedMonth;
  bool get isThisMonth => _selectedMonth == _monthOf(DateTime.now());
  bool get loaded => _loaded;
  bool get isLoading => _isLoading;
  bool get isScanning => _isScanning;
  String? get error => _error;
  ExpenseModel? get scannedExpense => _scannedExpense;
  List<ExpenseModel> get scannedExpenses => _scannedExpenses;

  List<ExpenseModel> inMonth(DateTime m) => _byMonth[_key(m)] ?? const [];
  MonthlySummaryModel? summaryOf(DateTime m) =>
      LocalStore.summarize(m, inMonth(m));
  MonthlySummaryModel? get monthlySummary => summaryOf(_selectedMonth);

  void startListening() {
    _expenseSub?.cancel();
    _expenseSub = _store.getAllExpenses().listen((rows) {
      _all = rows;
      _byMonth = {};
      for (final e in rows) {
        _byMonth.putIfAbsent(_key(e.date), () => []).add(e);
      }
      _loaded = true;
      notifyListeners();
    });
  }

  void changeMonth(DateTime month) {
    _selectedMonth = _monthOf(month);
    notifyListeners();
  }

  void moveMonth(int by) =>
      changeMonth(DateTime(_selectedMonth.year, _selectedMonth.month + by));

  /// 자주, 최근에 적은 곳부터.
  List<PlaceHint> places({required bool income, String query = ''}) {
    final q = query.trim().toLowerCase();
    final now = DateTime.now();
    final seen = <String, List<ExpenseModel>>{};
    for (final e in _all) {
      if (e.category.isIncome != income || e.storeName.isEmpty) continue;
      final n = e.storeName.toLowerCase();
      if (q.isNotEmpty && (!n.contains(q) || n == q)) continue;
      seen.putIfAbsent(e.storeName, () => []).add(e);
    }
    final rows = seen.entries
        .where((x) => q.isNotEmpty || x.value.length > 1)
        .toList();
    double score(List<ExpenseModel> l) =>
        l.length / (1 + now.difference(l.first.date).inDays.abs() / 30);
    rows.sort((a, b) => score(b.value).compareTo(score(a.value)));
    return [
      for (final r in rows.take(8))
        PlaceHint(
          r.key,
          r.value.first.category,
          _usual(r.value),
          r.value.first.paymentMethod,
          r.value.length,
        ),
    ];
  }

  /// 두 번 넘게 쓴 금액이 있으면 그 금액, 없으면 가장 최근 금액.
  static int _usual(List<ExpenseModel> l) {
    final n = <int, int>{};
    for (final e in l) {
      n[e.totalAmount] = (n[e.totalAmount] ?? 0) + 1;
    }
    var best = l.first.totalAmount;
    n.forEach((amount, c) {
      if (c > 1 && c > (n[best] ?? 0)) best = amount;
    });
    return best;
  }

  /// 전에 이 이름으로 고른 분류.
  ExpenseCategory? categoryFor(String name, {required bool income}) {
    final n = name.trim();
    for (final e in _all) {
      if (e.storeName == n && e.category.isIncome == income) return e.category;
    }
    return null;
  }

  Future<void> _run(String what, Future<void> Function() job) async {
    _isLoading = true;
    notifyListeners();
    try {
      await job();
      _error = null;
    } catch (e) {
      _error = '$what: $e';
    }
    _isLoading = false;
    notifyListeners();
  }

  Future<void> addExpense(ExpenseModel e) =>
      _run('저장하지 못했어요', () => _store.addExpense(e));
  Future<void> updateExpense(ExpenseModel e) =>
      _run('고치지 못했어요', () => _store.updateExpense(e));
  Future<void> deleteExpense(ExpenseModel e) =>
      _run('지우지 못했어요', () => _store.deleteExpense(e));

  Future<int> addMultipleExpenses(List<ExpenseModel> list) async {
    var saved = 0;
    await _run('일부를 저장하지 못했어요', () async {
      await Future.wait(list.map(_store.addExpense));
      saved = list.length;
    });
    return saved;
  }

  /// 영수증 읽기
  Future<void> scanReceipt({required XFile imageFile}) async {
    _isScanning = true;
    _error = null;
    _scannedExpense = null;
    notifyListeners();
    try {
      _scannedExpense = await _ocrService.processReceipt(imageFile: imageFile);
    } catch (e) {
      _error = '영수증을 읽지 못했어요: $e';
    }
    _isScanning = false;
    notifyListeners();
  }

  /// 은행·간편결제 앱 캡처 읽기
  Future<void> scanFinanceScreenshot({required XFile imageFile}) async {
    _isScanning = true;
    _error = null;
    _scannedExpenses = [];
    notifyListeners();
    try {
      _scannedExpenses = await _ocrService.processFinanceScreenshot(
        imageFile: imageFile,
      );
    } catch (e) {
      _error = '화면을 읽지 못했어요: $e';
    }
    _isScanning = false;
    notifyListeners();
  }

  void clearScanResult() {
    _scannedExpense = null;
    _scannedExpenses = [];
    _error = null;
    notifyListeners();
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _expenseSub?.cancel();
    super.dispose();
  }
}
