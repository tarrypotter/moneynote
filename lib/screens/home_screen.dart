import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../providers/expense_provider.dart';
import '../widgets/monthly_summary_card.dart';
import '../widgets/expense_card.dart';
import 'receipt_scan_screen.dart';
import 'expense_list_screen.dart';
import 'expense_detail_screen.dart';
import 'add_expense_screen.dart';
import 'note_list_screen.dart';
import 'settings_screen.dart';
import '../providers/theme_provider.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final expense = Provider.of<ExpenseProvider>(context, listen: false);
      expense.startListening();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: [
          _buildDashboard(),
          const ReceiptScanScreen(),
          const ExpenseListScreen(),
          const NoteListScreen(),
          const SettingsScreen(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) {
          setState(() => _currentIndex = index);
        },
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: '홈',
          ),
          NavigationDestination(
            icon: Icon(Icons.document_scanner_outlined),
            selectedIcon: Icon(Icons.document_scanner_rounded),
            label: '스캔',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long_rounded),
            label: '내역',
          ),
          NavigationDestination(
            icon: Icon(Icons.note_alt_outlined),
            selectedIcon: Icon(Icons.note_alt_rounded),
            label: '노트',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings_rounded),
            label: '설정',
          ),
        ],
      ),
      floatingActionButton: _currentIndex == 0
          ? FloatingActionButton.extended(
              onPressed: () {
                _showAddOptions(context);
              },
              icon: const Icon(Icons.add_rounded),
              label: const Text('추가하기'),
            )
          : null,
    );
  }

  Widget _buildDashboard() {
    final theme = Theme.of(context);
    return Consumer<ExpenseProvider>(
      builder: (context, expense, _) {
        return CustomScrollView(
          slivers: [
            // 앱바
            SliverAppBar(
              floating: true,
              title: Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          theme.colorScheme.primary,
                          theme.colorScheme.tertiary,
                        ],
                      ),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.receipt_long_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Text(
                    'MoneyNote',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                    ),
                  ),
                ],
              ),
              actions: [
                // 다크 모드 토글
                Consumer<ThemeProvider>(
                  builder: (context, themeProvider, _) {
                    return IconButton(
                      icon: Icon(
                        themeProvider.isDarkMode
                            ? Icons.dark_mode_rounded
                            : Icons.light_mode_rounded,
                      ),
                      onPressed: () =>
                          themeProvider.toggleTheme(!themeProvider.isDarkMode),
                      tooltip: themeProvider.isDarkMode
                          ? '밝은 모드로 전환'
                          : '다크 모드로 전환',
                    );
                  },
                ),
                // 월 선택
                TextButton.icon(
                  onPressed: () => _selectMonth(context, expense),
                  icon: const Icon(Icons.calendar_month_outlined, size: 18),
                  label: Text(
                    DateFormat('yyyy.MM').format(expense.selectedMonth),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),

            // 월간 요약 카드
            SliverToBoxAdapter(
              child: MonthlySummaryCard(
                summary: expense.monthlySummary,
                month: expense.selectedMonth,
                onPreviousMonth: () {
                  final prev = DateTime(expense.selectedMonth.year, expense.selectedMonth.month - 1);
                  expense.changeMonth(prev);
                },
                onNextMonth: () {
                  final next = DateTime(expense.selectedMonth.year, expense.selectedMonth.month + 1);
                  expense.changeMonth(next);
                },
              ),
            ),

            // 최근 내역 헤더
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '최근 내역',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (expense.expenses.length > 5)
                      TextButton(
                        onPressed: () {
                          setState(() => _currentIndex = 2);
                        },
                        child: const Text('전체 보기'),
                      ),
                  ],
                ),
              ),
            ),

            // 최근 내역 리스트
            if (expense.expenses.isEmpty)
              SliverToBoxAdapter(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(48),
                    child: Column(
                      children: [
                        Icon(
                          Icons.receipt_long_outlined,
                          size: 64,
                          color: theme.colorScheme.outlineVariant,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          '아직 최근 내역이 없어요',
                          style: TextStyle(
                            fontSize: 15,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '영수증을 스캔하거나 직접 입력해보세요!',
                          style: TextStyle(
                            fontSize: 13,
                            color: theme.colorScheme.outline,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else
              ...() {
                final recentExpenses = expense.expenses.take(10).toList();
                final grouped = <String, List<dynamic>>{};
                for (var exp in recentExpenses) {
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
                          return ExpenseCard(
                            expense: exp,
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => ExpenseDetailScreen(expense: exp),
                                ),
                              );
                            },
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

  void _showAddOptions(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Colors.redAccent,
                    child: Icon(Icons.remove_rounded, color: Colors.white),
                  ),
                  title: const Text('지출 추가', style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: const Text('사용한 금액을 기록해요'),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const AddExpenseScreen(initialIsIncome: false),
                      ),
                    );
                  },
                ),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Colors.green,
                    child: Icon(Icons.add_rounded, color: Colors.white),
                  ),
                  title: const Text('수입 추가', style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: const Text('들어온 금액을 기록해요'),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const AddExpenseScreen(initialIsIncome: true),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
