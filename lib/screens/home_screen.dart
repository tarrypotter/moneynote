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
import '../widgets/ui.dart';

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
    final wide = MediaQuery.sizeOf(context).width >= kWideWidth;
    final pages = IndexedStack(
      index: _currentIndex,
      children: [
        _buildDashboard(),
        const ReceiptScanScreen(),
        const ExpenseListScreen(),
        const NoteListScreen(),
        const SettingsScreen(),
      ],
    );
    // 다른 탭에서 뒤로 가면 앱이 꺼지지 않고 홈으로 온다.
    return PopScope(
      canPop: _currentIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _currentIndex = 0);
      },
      child: Scaffold(
        body: wide
            ? Row(
                children: [
                  NavigationRail(
                    extended: true,
                    minExtendedWidth: 200,
                    backgroundColor: Theme.of(
                      context,
                    ).colorScheme.surfaceContainer,
                    indicatorColor: Theme.of(
                      context,
                    ).colorScheme.primaryContainer,
                    leading: const SizedBox(height: 12),
                    selectedIndex: _currentIndex,
                    onDestinationSelected: _goTab,
                    destinations: [
                      for (final (icon, selected, label) in _tabs)
                        NavigationRailDestination(
                          icon: Icon(icon),
                          selectedIcon: Icon(selected),
                          label: Text(label),
                          padding: const EdgeInsets.symmetric(vertical: 4),
                        ),
                    ],
                  ),
                  Expanded(child: pages),
                ],
              )
            : pages,
        bottomNavigationBar: wide
            ? null
            : NavigationBar(
                selectedIndex: _currentIndex,
                onDestinationSelected: _goTab,
                labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
                destinations: [
                  for (final (icon, selected, label) in _tabs)
                    NavigationDestination(
                      icon: Icon(icon),
                      selectedIcon: Icon(selected),
                      label: label,
                    ),
                ],
              ),
        floatingActionButton: _currentIndex == 0 || _currentIndex == 2
            ? FloatingActionButton.extended(
                onPressed: () => _showAddOptions(context),
                icon: const Icon(Icons.add_rounded),
                label: const Text('추가하기'),
              )
            : null,
      ),
    );
  }

  static const _tabs = [
    (Icons.home_outlined, Icons.home_rounded, '홈'),
    (Icons.document_scanner_outlined, Icons.document_scanner_rounded, '스캔'),
    (Icons.receipt_long_outlined, Icons.receipt_long_rounded, '내역'),
    (Icons.note_alt_outlined, Icons.note_alt_rounded, '노트'),
    (Icons.settings_outlined, Icons.settings_rounded, '설정'),
  ];

  void _goTab(int index) => setState(() => _currentIndex = index);

  Widget _buildDashboard() {
    final theme = Theme.of(context);
    return Consumer<ExpenseProvider>(
      builder: (context, expense, _) {
        return LayoutBuilder(
          builder: (context, box) => CustomScrollView(
            slivers: [
              for (final sliver in <Widget>[
                // 앱바
                SliverAppBar(
                  floating: true,
                  titleSpacing: sideSpace(box.maxWidth) + 16,
                  actionsPadding: EdgeInsets.only(
                    right: sideSpace(box.maxWidth) + 8,
                  ),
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
                            theme.brightness == Brightness.dark
                                ? Icons.light_mode_outlined
                                : Icons.dark_mode_outlined,
                          ),
                          onPressed: () => themeProvider.toggleTheme(
                            theme.brightness == Brightness.light,
                          ),
                          tooltip: theme.brightness == Brightness.dark
                              ? '밝은 화면으로'
                              : '어두운 화면으로',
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
                      final prev = DateTime(
                        expense.selectedMonth.year,
                        expense.selectedMonth.month - 1,
                      );
                      expense.changeMonth(prev);
                    },
                    onNextMonth: () {
                      final next = DateTime(
                        expense.selectedMonth.year,
                        expense.selectedMonth.month + 1,
                      );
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
                                fontSize: 16,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '첫 기록을 남겨 보세요',
                              style: TextStyle(
                                fontSize: 14,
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
                      final dateStr = DateFormat(
                        'MM.dd (E)',
                        'ko_KR',
                      ).format(exp.date);
                      grouped.putIfAbsent(dateStr, () => []).add(exp);
                    }

                    return grouped.entries.expand((entry) {
                      return [
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.only(
                              left: 20,
                              right: 20,
                              top: 16,
                              bottom: 8,
                            ),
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
                          delegate: SliverChildBuilderDelegate((
                            context,
                            index,
                          ) {
                            final exp = entry.value[index];
                            return ExpenseCard(
                              expense: exp,
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        ExpenseDetailScreen(expense: exp),
                                  ),
                                );
                              },
                            );
                          }, childCount: entry.value.length),
                        ),
                      ];
                    }).toList();
                  }(),

                const SliverToBoxAdapter(child: SizedBox(height: 100)),
              ])
                sliver is SliverAppBar
                    ? sliver
                    : SliverPadding(
                        padding: sideGap(box.maxWidth),
                        sliver: sliver,
                      ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _selectMonth(
    BuildContext context,
    ExpenseProvider expense,
  ) async {
    final picked = await pickMonth(context, expense.selectedMonth);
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
                    backgroundColor: Color(0xFFBA1A1A),
                    child: Icon(Icons.remove_rounded, color: Colors.white),
                  ),
                  title: const Text(
                    '지출 추가',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text('사용한 금액을 기록해요'),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            const AddExpenseScreen(initialIsIncome: false),
                      ),
                    );
                  },
                ),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFF1B7A33),
                    child: Icon(Icons.add_rounded, color: Colors.white),
                  ),
                  title: const Text(
                    '수입 추가',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text('들어온 금액을 기록해요'),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            const AddExpenseScreen(initialIsIncome: true),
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
