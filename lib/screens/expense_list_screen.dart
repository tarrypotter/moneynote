import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../providers/expense_provider.dart';
import '../models/category_model.dart';
import '../widgets/expense_card.dart';
import '../widgets/category_chip.dart';
import 'expense_detail_screen.dart';

class ExpenseListScreen extends StatefulWidget {
  const ExpenseListScreen({super.key});

  @override
  State<ExpenseListScreen> createState() => _ExpenseListScreenState();
}

class _ExpenseListScreenState extends State<ExpenseListScreen> {
  ExpenseCategory? _selectedCategory;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final formatter = NumberFormat('#,###', 'ko_KR');

    return Consumer<ExpenseProvider>(
      builder: (context, expense, _) {
        final filteredExpenses = _selectedCategory == null
            ? expense.expenses
            : expense.expenses
                  .where((e) => e.category == _selectedCategory)
                  .toList();

        final filteredIncome = filteredExpenses
            .where((e) => e.type == 'income')
            .fold<int>(0, (sum, e) => sum + e.totalAmount);

        final filteredExpense = filteredExpenses
            .where((e) => e.type == 'expense')
            .fold<int>(0, (sum, e) => sum + e.totalAmount);

        return CustomScrollView(
          slivers: [
            SliverAppBar(
              floating: true,
              title: const Text(
                '수입/지출 내역',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              actions: [
                TextButton.icon(
                  onPressed: () => _selectMonth(context, expense),
                  icon: const Icon(Icons.calendar_month_outlined, size: 18),
                  label: Text(
                    DateFormat('yyyy.MM').format(expense.selectedMonth),
                  ),
                ),
              ],
            ),

            // 카테고리 필터
            SliverToBoxAdapter(
              child: SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: CategoryChip(
                        category: ExpenseCategory.other,
                        isSelected: _selectedCategory == null,
                        onTap: () => setState(() => _selectedCategory = null),
                      ),
                    ),
                    ...ExpenseCategory.values
                        .where((c) => c != ExpenseCategory.other)
                        .map(
                          (category) => Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: CategoryChip(
                              category: category,
                              isSelected: _selectedCategory == category,
                              onTap: () => setState(() {
                                _selectedCategory =
                                    _selectedCategory == category
                                    ? null
                                    : category;
                              }),
                            ),
                          ),
                        ),
                  ],
                ),
              ),
            ),

            // 합계
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${filteredExpenses.length}건',
                      style: TextStyle(
                        fontSize: 13,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    Row(
                      children: [
                        if (filteredIncome > 0) ...[
                          Text(
                            '수입 ${formatter.format(filteredIncome)}원',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Colors.green.shade600,
                            ),
                          ),
                          if (filteredExpense > 0)
                            Text(
                              '  |  ',
                              style: TextStyle(
                                fontSize: 14,
                                color: theme.colorScheme.outlineVariant,
                              ),
                            ),
                        ],
                        if (filteredExpense > 0 || filteredIncome == 0)
                          Text(
                            '지출 ${formatter.format(filteredExpense)}원',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: theme.colorScheme.error,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            // 지출 리스트
            if (filteredExpenses.isEmpty)
              SliverToBoxAdapter(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(48),
                    child: Column(
                      children: [
                        Icon(
                          Icons.search_off_rounded,
                          size: 48,
                          color: theme.colorScheme.outlineVariant,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _selectedCategory != null
                              ? '해당 카테고리의 내역이 없어요'
                              : '이 달의 내역이 없어요',
                          style: TextStyle(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else
              ...() {
                final grouped = <String, List<dynamic>>{};
                for (var exp in filteredExpenses) {
                  final dateStr = DateFormat('MM.dd (E)', 'ko_KR').format(exp.date);
                  grouped.putIfAbsent(dateStr, () => []).add(exp);
                }

                return grouped.entries.expand((entry) {
                  return [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.only(left: 20, right: 20, top: 16, bottom: 8),
                        child: Text(
                          entry.key,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                    SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final exp = entry.value[index];
                          return Dismissible(
                            key: Key(exp.id),
                            direction: DismissDirection.endToStart,
                            background: Container(
                              alignment: Alignment.centerRight,
                              padding: const EdgeInsets.only(right: 20),
                              margin: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.error,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: const Icon(
                                Icons.delete_rounded,
                                color: Colors.white,
                              ),
                            ),
                            confirmDismiss: (direction) async {
                              return await showDialog<bool>(
                                context: context,
                                builder: (context) => AlertDialog(
                                  title: const Text('삭제 확인'),
                                  content: const Text('이 내역을 삭제하시겠습니까?'),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(context, false),
                                      child: const Text('취소'),
                                    ),
                                    FilledButton(
                                      onPressed: () => Navigator.pop(context, true),
                                      style: FilledButton.styleFrom(
                                        backgroundColor: theme.colorScheme.error,
                                      ),
                                      child: const Text('삭제'),
                                    ),
                                  ],
                                ),
                              );
                            },
                            onDismissed: (direction) {
                              expense.deleteExpense(exp);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: const Text('내역이 삭제되었습니다'),
                                  behavior: SnackBarBehavior.floating,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              );
                            },
                            child: ExpenseCard(
                              expense: exp,
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => ExpenseDetailScreen(expense: exp),
                                ),
                              ),
                            ),
                          );
                        },
                        childCount: entry.value.length,
                      ),
                    ),
                  ];
                }).toList();
              }(),

            const SliverToBoxAdapter(child: SizedBox(height: 100)),
          ],
        );
      },
    );
  }

  Future<void> _selectMonth(
    BuildContext context,
    ExpenseProvider expense,
  ) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: expense.selectedMonth,
      firstDate: DateTime(2020),
      lastDate: now,
      initialDatePickerMode: DatePickerMode.year,
    );
    if (picked != null) {
      expense.changeMonth(DateTime(picked.year, picked.month));
    }
  }
}
