import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../providers/expense_provider.dart';
import '../services/local_store.dart';
import '../models/expense_model.dart';
import '../models/category_model.dart';
import '../widgets/category_chip.dart';
import '../widgets/ui.dart';

class AddExpenseScreen extends StatefulWidget {
  final bool initialIsIncome;
  final ExpenseModel? editingExpense;

  const AddExpenseScreen({
    super.key,
    this.initialIsIncome = false,
    this.editingExpense,
  });

  @override
  State<AddExpenseScreen> createState() => _AddExpenseScreenState();
}

class _AddExpenseScreenState extends State<AddExpenseScreen> {
  final _formKey = GlobalKey<FormState>();
  final _storeNameCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _memoCtrl = TextEditingController();
  DateTime _selectedDate = DateTime.now();
  late bool _isIncome;
  late ExpenseCategory _selectedCategory;
  String _paymentMethod = '카드';

  @override
  void initState() {
    super.initState();
    if (widget.editingExpense != null) {
      final exp = widget.editingExpense!;
      _isIncome = exp.type == 'income';
      _storeNameCtrl.text = exp.storeName;
      _amountCtrl.text = exp.totalAmount.toString();
      _memoCtrl.text = exp.memo ?? '';
      _selectedDate = exp.date;
      _selectedCategory = exp.category;
      _paymentMethod = exp.paymentMethod;
    } else {
      _isIncome = widget.initialIsIncome;
      _selectedCategory = _isIncome
          ? ExpenseCategory.salary
          : ExpenseCategory.food;
    }
  }

  @override
  void dispose() {
    _storeNameCtrl.dispose();
    _amountCtrl.dispose();
    _memoCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.editingExpense != null
              ? (_isIncome ? '수입 수정' : '지출 수정')
              : (_isIncome ? '수입 추가' : '지출 추가'),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: Form(
        key: _formKey,
        child: LayoutBuilder(
          builder: (context, box) => ListView(
            padding: EdgeInsets.symmetric(
              horizontal: sideSpace(box.maxWidth, max: 640) + 20,
              vertical: 20,
            ),
            children: [
              // 수입/지출 선택
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('지출')),
                  ButtonSegment(value: true, label: Text('수입')),
                ],
                selected: {_isIncome},
                onSelectionChanged: (v) {
                  setState(() {
                    _isIncome = v.first;
                    _selectedCategory = _isIncome
                        ? ExpenseCategory.salary
                        : ExpenseCategory.food;
                  });
                },
              ),
              const SizedBox(height: 16),

              // 가게명
              TextFormField(
                controller: _storeNameCtrl,
                decoration: InputDecoration(
                  labelText: _isIncome ? '들어온 곳' : '가게명',
                  prefixIcon: Icon(
                    _isIncome ? Icons.label_outline : Icons.store_outlined,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  filled: true,
                  fillColor: theme.colorScheme.surfaceContainerHighest
                      .withValues(alpha: 0.3),
                ),
                validator: (v) => v == null || v.isEmpty
                    ? (_isIncome ? '들어온 곳을 적어 주세요' : '가게명을 적어 주세요')
                    : null,
              ),
              const SizedBox(height: 16),

              // 금액
              TextFormField(
                controller: _amountCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: '금액',
                  prefixIcon: const Icon(Icons.payments_outlined),
                  suffixText: '원',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  filled: true,
                  fillColor: theme.colorScheme.surfaceContainerHighest
                      .withValues(alpha: 0.3),
                ),
                validator: (v) {
                  if (v == null || v.isEmpty) return '금액을 적어 주세요';
                  if (int.tryParse(v.replaceAll(',', '')) == null) {
                    return '숫자만 적어 주세요';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // 날짜
              InkWell(
                onTap: _pickDate,
                borderRadius: BorderRadius.circular(14),
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: '날짜',
                    prefixIcon: const Icon(Icons.calendar_today_outlined),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    filled: true,
                    fillColor: theme.colorScheme.surfaceContainerHighest
                        .withValues(alpha: 0.3),
                  ),
                  child: Text(
                    DateFormat(
                      'yyyy년 M월 d일 (E)',
                      'ko_KR',
                    ).format(_selectedDate),
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // 카테고리
              Text(
                '카테고리',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: ExpenseCategory.values
                    .where((cat) => cat.isIncome == _isIncome)
                    .map(
                      (cat) => CategoryChip(
                        category: cat,
                        isSelected: _selectedCategory == cat,
                        onTap: () => setState(() => _selectedCategory = cat),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 20),

              // 결제수단
              Text(
                _isIncome ? '받은 방법' : '결제수단',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: '카드', label: Text('카드')),
                  ButtonSegment(value: '현금', label: Text('현금')),
                  ButtonSegment(value: '간편결제', label: Text('간편결제')),
                ],
                selected: {_paymentMethod},
                onSelectionChanged: (v) =>
                    setState(() => _paymentMethod = v.first),
              ),
              const SizedBox(height: 16),

              // 메모
              TextFormField(
                controller: _memoCtrl,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: '메모',
                  prefixIcon: const Icon(Icons.note_outlined),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  filled: true,
                  fillColor: theme.colorScheme.surfaceContainerHighest
                      .withValues(alpha: 0.3),
                ),
              ),
              const SizedBox(height: 32),

              // 저장
              Consumer<ExpenseProvider>(
                builder: (context, expense, _) {
                  return SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton.icon(
                      onPressed: expense.isLoading ? null : _save,
                      icon: expense.isLoading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.save_rounded),
                      label: Text(
                        expense.isLoading
                            ? '처리 중...'
                            : (widget.editingExpense != null ? '수정하기' : '저장하기'),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: FilledButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: _selectedDate.isAfter(DateTime.now())
          ? _selectedDate
          : DateTime.now(),
    );
    if (picked != null) setState(() => _selectedDate = picked);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final expense = Provider.of<ExpenseProvider>(context, listen: false);

    expense.clearError();

    try {
      final amountStr = _amountCtrl.text
          .replaceAll(',', '')
          .replaceAll(' ', '');
      final amount = int.tryParse(amountStr);

      if (amount == null) {
        showToast(context, '금액을 다시 확인해 주세요', error: true);
        return;
      }

      final model = ExpenseModel(
        id: widget.editingExpense?.id ?? '',
        userId: kLocalUserId,
        storeName: _storeNameCtrl.text.trim(),
        date: _selectedDate,
        totalAmount: amount,
        items: widget.editingExpense?.items ?? [],
        category: _selectedCategory,
        paymentMethod: _paymentMethod,
        receiptImageUrl: widget.editingExpense?.receiptImageUrl,
        createdAt: widget.editingExpense?.createdAt ?? DateTime.now(),
        memo: _memoCtrl.text.trim().isNotEmpty ? _memoCtrl.text.trim() : null,
        type: _isIncome ? 'income' : 'expense',
      );

      if (widget.editingExpense != null) {
        await expense.updateExpense(model);
      } else {
        await expense.addExpense(model);
      }

      if (mounted) {
        if (expense.error == null) {
          showToast(
            context,
            widget.editingExpense != null ? '내역을 고쳤어요' : '내역을 저장했어요',
          );
          Navigator.pop(context);
        } else {
          showToast(context, expense.error!, error: true);
        }
      }
    } catch (e) {
      if (mounted) {
        showToast(context, '저장하지 못했어요: $e', error: true);
      }
    }
  }
}
