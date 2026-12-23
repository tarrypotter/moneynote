import 'package:flutter/material.dart';
import '../models/expense_model.dart';
import '../models/monthly_summary_model.dart';

import '../services/local_store.dart';
import '../services/receipt_ocr_service.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:async';

class ExpenseProvider extends ChangeNotifier {
  final LocalStore _store = LocalStore.instance;
  final ReceiptOcrService _ocrService = ReceiptOcrService();

  List<ExpenseModel> _expenses = [];
  MonthlySummaryModel? _monthlySummary;
  DateTime _selectedMonth = DateTime.now();
  bool _isLoading = false;
  bool _isScanning = false;
  String? _error;
  ExpenseModel? _scannedExpense;
  // 금융 앱 캡처 다중 항목 결과
  List<ExpenseModel> _scannedExpenses = [];

  StreamSubscription? _expenseSub;

  List<ExpenseModel> get expenses => _expenses;
  MonthlySummaryModel? get monthlySummary => _monthlySummary;
  DateTime get selectedMonth => _selectedMonth;
  bool get isLoading => _isLoading;
  bool get isScanning => _isScanning;
  String? get error => _error;
  ExpenseModel? get scannedExpense => _scannedExpense;
  List<ExpenseModel> get scannedExpenses => _scannedExpenses;

  /// 월 변경
  void setMonth(DateTime month) {
    _selectedMonth = month;
    notifyListeners();
  }

  /// 선택한 달의 기록 구독 시작
  void startListening() {
    _expenseSub?.cancel();
    final month = _selectedMonth;
    _expenseSub = _store.getExpenses(month).listen((expenses) {
      _expenses = expenses;
      _monthlySummary = LocalStore.summarize(month, expenses);
      notifyListeners();
    });
  }

  /// 월 변경 시 재구독
  void changeMonth(DateTime month) {
    _selectedMonth = month;
    startListening();
    notifyListeners();
  }

  /// 지출 추가
  Future<void> addExpense(ExpenseModel expense) async {
    _isLoading = true;
    notifyListeners();
    try {
      await _store.addExpense(expense);
      _error = null;
    } catch (e) {
      _error = '저장 실패: $e';
    }
    _isLoading = false;
    notifyListeners();
  }

  /// 지출 수정
  Future<void> updateExpense(ExpenseModel newExpense) async {
    _isLoading = true;
    notifyListeners();
    try {
      await _store.updateExpense(newExpense);
      _error = null;
    } catch (e) {
      _error = '수정 실패: $e';
    }
    _isLoading = false;
    notifyListeners();
  }

  /// 지출 삭제
  Future<void> deleteExpense(ExpenseModel expense) async {
    _isLoading = true;
    notifyListeners();
    try {
      await _store.deleteExpense(expense);
      _error = null;
    } catch (e) {
      _error = '삭제 실패: $e';
    }
    _isLoading = false;
    notifyListeners();
  }

  /// 영수증 스캔 (OCR)
  Future<void> scanReceipt({required XFile imageFile}) async {
    _isScanning = true;
    _error = null;
    _scannedExpense = null;
    notifyListeners();

    try {
      final expense = await _ocrService.processReceipt(
        imageFile: imageFile,
      );
      _scannedExpense = expense;
    } catch (e) {
      _error = '영수증 분석 실패: $e';
    }
    _isScanning = false;
    notifyListeners();
  }

  /// 금융 앱 스크린샷 스캔 (다중 항목)
  Future<void> scanFinanceScreenshot({required XFile imageFile}) async {
    _isScanning = true;
    _error = null;
    _scannedExpenses = [];
    notifyListeners();

    try {
      final expenses = await _ocrService.processFinanceScreenshot(
        imageFile: imageFile,
      );
      _scannedExpenses = expenses;
    } catch (e) {
      _error = '화면 분석 실패: $e';
    }
    _isScanning = false;
    notifyListeners();
  }

  /// 다중 항목 병렬 일괄 저장 (순차 대신 동시 실행 → n배 빠름)
  Future<int> addMultipleExpenses(List<ExpenseModel> expensesToSave) async {
    _isLoading = true;
    notifyListeners();
    int savedCount = 0;
    try {
      await Future.wait(
        expensesToSave.map((expense) => _store.addExpense(expense)),
      );
      savedCount = expensesToSave.length;
      _error = null;
    } catch (e) {
      _error = '일부 항목 저장 실패: $e';
    }
    _isLoading = false;
    notifyListeners();
    return savedCount;
  }

  /// 스캔 결과 초기화
  void clearScanResult() {
    _scannedExpense = null;
    _scannedExpenses = [];
    _error = null;
    notifyListeners();
  }

  /// 오류 초기화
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
