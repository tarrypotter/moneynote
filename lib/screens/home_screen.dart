import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/book_provider.dart';
import '../services/backup_file.dart';
import '../widgets/ui.dart';
import 'add_expense_screen.dart';
import 'dashboard.dart';
import 'expense_list_screen.dart';
import 'note_editor_screen.dart';
import 'note_list_screen.dart';
import 'receipt_scan_screen.dart';
import 'stats_screen.dart';

/// 네 화면과 메뉴를 담는 틀.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  static HomeScreenState of(BuildContext c) =>
      c.findAncestorStateOfType<HomeScreenState>()!;

  @override
  State<HomeScreen> createState() => HomeScreenState();
}

class HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  int _index = 0;
  final listKey = GlobalKey<ExpenseListScreenState>();

  static const _tabs = [
    (Icons.home_outlined, Icons.home_rounded, '홈'),
    (Icons.receipt_long_outlined, Icons.receipt_long_rounded, '내역'),
    (Icons.bar_chart_outlined, Icons.bar_chart_rounded, '통계'),
    (Icons.sticky_note_2_outlined, Icons.sticky_note_2_rounded, '노트'),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await context.read<BookProvider>().load();
      await _recordDue();
      if (!mounted) return;
      switch (takeShortcut()) {
        case 'add':
          pushPage(context, const AddExpenseScreen());
        case 'scan':
          pushPage(context, const ReceiptScanScreen());
        case 'note':
          goTab(3);
          pushPage(context, const NoteEditorScreen());
        case 'stats':
          goTab(2);
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _recordDue();
  }

  bool _recording = false;
  Future<void> _recordDue() async {
    if (_recording || !mounted) return;
    _recording = true;
    final made = await context.read<BookProvider>().recordDue();
    _recording = false;
    if (made.isEmpty || !mounted) return;
    showToast(
      context,
      made.length == 1
          ? '${made.first.storeName} ${comma(made.first.totalAmount)}원을 적었어요'
          : '반복 내역 ${made.length}건을 적었어요',
    );
  }

  void goTab(int i) {
    if (_index == 1 && i != 1) listKey.currentState?.closeSearch();
    setState(() => _index = i);
  }

  void openList({String? query, dynamic category}) {
    goTab(1);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => listKey.currentState?.show(query: query, category: category),
    );
  }

  void _fab() {
    if (_index == 3) {
      pushPage(context, const NoteEditorScreen());
    } else {
      pushPage(
        context,
        AddExpenseScreen(date: listKey.currentState?.calendarDay(_index == 1)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final rail = useRail(context);
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= kWideWidth && size.height >= 480;
    final s = Theme.of(context).colorScheme;
    final pages = IndexedStack(
      index: _index,
      children: [
        const Dashboard(),
        ExpenseListScreen(key: listKey),
        const StatsScreen(),
        const NoteListScreen(),
      ],
    );
    final add = _index == 3 ? '새 노트' : '적기';
    // 다른 탭에서 뒤로 가면 앱이 꺼지지 않고 홈으로 온다.
    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_index == 1 && (listKey.currentState?.closeSearch() ?? false)) {
          return;
        }
        goTab(0);
      },
      child: Scaffold(
        body: rail
            ? SafeArea(
                right: false,
                child: Row(
                  children: [
                    NavigationRail(
                      extended: wide,
                      minExtendedWidth: 196,
                      minWidth: 76,
                      scrollable: true,
                      backgroundColor: s.surface,
                      indicatorColor: s.primaryContainer,
                      labelType: wide
                          ? NavigationRailLabelType.none
                          : size.height < 480
                          ? NavigationRailLabelType.none
                          : NavigationRailLabelType.all,
                      leading: Padding(
                        padding: EdgeInsets.symmetric(
                          vertical: size.height < 480 ? 4 : 14,
                        ),
                        child: wide
                            ? SizedBox(
                                width: 164,
                                child: FloatingActionButton.extended(
                                  heroTag: null,
                                  elevation: 0,
                                  onPressed: _fab,
                                  icon: const Icon(Icons.add_rounded),
                                  label: Text(add),
                                ),
                              )
                            : FloatingActionButton(
                                heroTag: null,
                                elevation: 0,
                                tooltip: add,
                                onPressed: _fab,
                                child: const Icon(Icons.add_rounded),
                              ),
                      ),
                      selectedIndex: _index,
                      onDestinationSelected: goTab,
                      selectedLabelTextStyle: TextStyle(
                        fontFamily: 'Pretendard',
                        fontSize: wide ? 15 : 12,
                        fontWeight: FontWeight.w700,
                        color: s.primary,
                      ),
                      unselectedLabelTextStyle: TextStyle(
                        fontFamily: 'Pretendard',
                        fontSize: wide ? 15 : 12,
                        fontWeight: FontWeight.w600,
                        color: s.onSurfaceVariant,
                      ),
                      destinations: [
                        for (final (icon, on, label) in _tabs)
                          NavigationRailDestination(
                            icon: Icon(icon),
                            selectedIcon: Icon(on, color: s.primary),
                            label: Text(label),
                          ),
                      ],
                    ),
                    Expanded(child: pages),
                  ],
                ),
              )
            : pages,
        bottomNavigationBar: rail
            ? null
            : DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: s.outlineVariant)),
                ),
                child: NavigationBar(
                  selectedIndex: _index,
                  onDestinationSelected: goTab,
                  destinations: [
                    for (final (icon, on, label) in _tabs)
                      NavigationDestination(
                        icon: Icon(icon),
                        selectedIcon: Icon(on),
                        label: label,
                      ),
                  ],
                ),
              ),
        floatingActionButton: rail
            ? null
            : FloatingActionButton.extended(
                onPressed: _fab,
                icon: const Icon(Icons.add_rounded),
                label: Text(
                  add,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
      ),
    );
  }
}
