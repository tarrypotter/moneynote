import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/category_model.dart';
import '../models/expense_model.dart';
import '../providers/expense_provider.dart';
import '../widgets/expense_card.dart';
import '../widgets/ui.dart';
import 'add_expense_screen.dart';
import 'expense_detail_screen.dart';

class ExpenseListScreen extends StatefulWidget {
  const ExpenseListScreen({super.key});

  @override
  State<ExpenseListScreen> createState() => ExpenseListScreenState();
}

class ExpenseListScreenState extends State<ExpenseListScreen> {
  final _query = TextEditingController();
  final _focus = FocusNode();
  ExpenseCategory? _category;
  bool? _income; // null이면 전체
  bool _calendar = false;
  bool _searching = false;
  DateTime? _day;

  @override
  void dispose() {
    _query.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// 다른 화면에서 골라 들어올 때.
  void show({String? query, dynamic category}) => setState(() {
    _query.text = query ?? '';
    _searching = query != null;
    _category = category is ExpenseCategory ? category : null;
    _income = null;
    _calendar = false;
  });

  DateTime? calendarDay(bool here) => here && _calendar ? _day : null;

  bool _match(ExpenseModel e) {
    if (_income != null && e.category.isIncome != _income) return false;
    if (_category != null && e.category != _category) return false;
    final q = _query.text.trim().toLowerCase();
    if (q.isEmpty) return true;
    final digits = q.replaceAll(',', '');
    return '${e.storeName} ${e.memo ?? ''} ${e.category.label} ${e.paymentMethod} ${e.items.map((i) => i.name).join(' ')}'
            .toLowerCase()
            .contains(q) ||
        (int.tryParse(digits) != null && '${e.totalAmount}'.contains(digits));
  }

  Future<void> _delete(ExpenseModel e) async {
    final x = context.read<ExpenseProvider>();
    await x.deleteExpense(e);
    if (!mounted) return;
    showToast(context, '지웠어요', undo: () => x.addExpense(e));
  }

  @override
  Widget build(BuildContext context) {
    final x = context.watch<ExpenseProvider>();
    final s = Theme.of(context).colorScheme;
    final everywhere = _searching && _query.text.trim().isNotEmpty;
    final rows = (everywhere ? x.all : x.expenses).where(_match).toList();
    final out = rows
        .where((e) => !e.category.isIncome)
        .fold(0, (a, e) => a + e.totalAmount);
    final inn = rows
        .where((e) => e.category.isIncome)
        .fold(0, (a, e) => a + e.totalAmount);

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        titleSpacing: 20,
        title: _searching
            ? TextField(
                controller: _query,
                focusNode: _focus,
                textInputAction: TextInputAction.search,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  hintText: '이름, 메모, 금액',
                  isDense: true,
                  prefixIcon: Icon(Icons.search_rounded, size: 21),
                  contentPadding: EdgeInsets.symmetric(vertical: 11),
                ),
              )
            : const Text('내역'),
        actions: [
          if (_searching)
            IconButton(
              icon: const Icon(Icons.close_rounded),
              tooltip: '찾기 닫기',
              onPressed: _closeSearch,
            )
          else ...[
            IconButton(
              icon: Icon(
                _calendar
                    ? Icons.view_agenda_outlined
                    : Icons.calendar_month_outlined,
              ),
              tooltip: _calendar ? '목록으로 보기' : '달력으로 보기',
              onPressed: () => setState(() => _calendar = !_calendar),
            ),
            IconButton(
              icon: const Icon(Icons.search_rounded),
              tooltip: '찾기',
              onPressed: () {
                setState(() => _searching = true);
                WidgetsBinding.instance.addPostFrameCallback(
                  (_) => _focus.requestFocus(),
                );
              },
            ),
          ],
          const SizedBox(width: 6),
        ],
      ),
      body: MonthSwipe(
        onMove: everywhere ? (_) {} : null,
        child: LayoutBuilder(
          builder: (context, box) {
            final side = sideSpace(box.maxWidth) + 16;
            final head = <Widget>[
              if (!everywhere)
                Transform.translate(
                  offset: const Offset(-10, 0),
                  child: const MonthBar(),
                ),
              SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final (v, t) in [
                      (null, '전체'),
                      (false, '지출'),
                      (true, '수입'),
                    ])
                      _pill(
                        t,
                        _income == v && (v != null || _category == null),
                        () => setState(() {
                          _income = v;
                          if (v == null || _category?.isIncome != v) {
                            _category = null;
                          }
                        }),
                      ),
                    _pill(
                      _category?.label ?? '분류',
                      _category != null,
                      () => _category != null
                          ? setState(() => _category = null)
                          : _pickCategory(rows),
                      icon: _category != null
                          ? Icons.close_rounded
                          : Icons.expand_more_rounded,
                    ),
                  ],
                ),
              ),
            ];
            if (_calendar && !everywhere) {
              return _calendarView(rows, head, side, box.maxWidth);
            }
            if (rows.isEmpty) {
              return ListView(
                padding: EdgeInsets.fromLTRB(side, 0, side, endSpace(context)),
                children: [
                  ...head,
                  const SizedBox(height: 24),
                  EmptyBox(
                    icon: everywhere || _category != null || _income != null
                        ? Icons.search_off_rounded
                        : Icons.receipt_long_rounded,
                    text: everywhere
                        ? '찾는 내역이 없어요'
                        : '${x.selectedMonth.month}월 내역이 없어요',
                  ),
                ],
              );
            }
            final days = _byDay(rows);
            return CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: EdgeInsets.symmetric(horizontal: side),
                  sliver: SliverList.list(
                    children: [
                      ...head,
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                everywhere
                                    ? '모든 달에서 ${rows.length}건'
                                    : '${rows.length}건',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: s.onSurfaceVariant,
                                ),
                              ),
                            ),
                            if (inn > 0)
                              Text(
                                won(context, inn, sign: '+'),
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: incomeColor(context),
                                ),
                              ),
                            if (inn > 0 && out > 0) const SizedBox(width: 10),
                            if (out > 0)
                              Text(
                                won(context, out, sign: '-'),
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    side,
                    0,
                    side,
                    endSpace(context),
                  ),
                  sliver: SliverList.separated(
                    itemCount: days.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, i) => _dayPanel(days[i]),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  List<List<ExpenseModel>> _byDay(List<ExpenseModel> rows) {
    final out = <List<ExpenseModel>>[];
    for (final e in rows) {
      if (out.isNotEmpty && DateUtils.isSameDay(out.last.first.date, e.date)) {
        out.last.add(e);
      } else {
        out.add([e]);
      }
    }
    return out;
  }

  Widget _dayPanel(List<ExpenseModel> rows) {
    final s = Theme.of(context).colorScheme;
    final d = rows.first.date;
    return Panel(
      padding: const EdgeInsets.only(bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DayHeader(day: d, rows: rows),
          for (final e in rows)
            Dismissible(
              key: ValueKey(e.id),
              direction: DismissDirection.endToStart,
              background: Container(
                color: s.error,
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: 22),
                child: Icon(Icons.delete_outline_rounded, color: s.onError),
              ),
              onDismissed: (_) => _delete(e),
              child: ExpenseTile(
                expense: e,
                onTap: () => pushPage(context, ExpenseDetailScreen(expense: e)),
              ),
            ),
        ],
      ),
    );
  }

  Widget _calendarView(
    List<ExpenseModel> rows,
    List<Widget> head,
    double side,
    double width,
  ) {
    final x = context.read<ExpenseProvider>();
    final s = Theme.of(context).colorScheme;
    final m = x.selectedMonth;
    final now = DateTime.now();
    final days = DateTime(m.year, m.month + 1, 0).day;
    final lead = DateTime(m.year, m.month).weekday % 7;
    if (_day == null || _day!.year != m.year || _day!.month != m.month) {
      _day = x.isThisMonth ? DateTime(m.year, m.month, now.day) : m;
    }
    final out = <int, int>{}, inn = <int, int>{};
    for (final e in rows) {
      final t = e.category.isIncome ? inn : out;
      t[e.date.day] = (t[e.date.day] ?? 0) + e.totalAmount;
    }
    final red = Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFFEE9A92)
        : const Color(0xFFC0504A);
    final grid = Panel(
      padding: const EdgeInsets.fromLTRB(8, 12, 8, 10),
      child: Column(
        children: [
          Row(
            children: [
              for (final (i, w) in ['일', '월', '화', '수', '목', '금', '토'].indexed)
                Expanded(
                  child: Text(
                    w,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: i == 0 ? red : s.outline,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          for (var r = 0; r * 7 < lead + days; r++)
            Row(
              children: [
                for (var c = 0; c < 7; c++)
                  Expanded(
                    child: () {
                      final d = r * 7 + c - lead + 1;
                      if (d < 1 || d > days) return const SizedBox(height: 58);
                      final on = _day!.day == d;
                      final today = x.isThisMonth && d == now.day;
                      return Semantics(
                        button: true,
                        selected: on,
                        label:
                            '${m.month}월 $d일${out[d] == null ? '' : ' 지출 ${comma(out[d]!)}원'}',
                        excludeSemantics: true,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => setState(
                            () => _day = DateTime(m.year, m.month, d),
                          ),
                          child: Container(
                            height: 58,
                            padding: const EdgeInsets.only(top: 6),
                            decoration: BoxDecoration(
                              color: on ? s.primaryContainer : null,
                              borderRadius: BorderRadius.circular(12),
                              border: today
                                  ? Border.all(color: s.primary, width: 1.5)
                                  : null,
                            ),
                            child: Column(
                              children: [
                                Text(
                                  '$d',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    height: 1.2,
                                    fontWeight: FontWeight.w600,
                                    color: c == 0 ? red : s.onSurface,
                                  ),
                                ),
                                if (inn[d] != null)
                                  _mini(
                                    '+${wonShort(context, inn[d]!)}',
                                    incomeColor(context),
                                  ),
                                if (out[d] != null)
                                  _mini(
                                    wonShort(context, out[d]!),
                                    s.onSurfaceVariant,
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }(),
                  ),
              ],
            ),
        ],
      ),
    );
    final list = rows.where((e) => e.date.day == _day!.day).toList();
    final day = list.isEmpty
        ? Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  DateFormat('M월 d일 (E)', 'ko_KR').format(_day!),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: s.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 10),
                FilledButton.tonal(
                  onPressed: () =>
                      pushPage(context, AddExpenseScreen(date: _day)),
                  child: const Text('이 날 적기'),
                ),
              ],
            ),
          )
        : _dayPanel(list);
    return ListView(
      padding: EdgeInsets.fromLTRB(side, 0, side, endSpace(context)),
      children: [
        ...head,
        const SizedBox(height: 8),
        if (width >= kTwoCols)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: grid),
              const SizedBox(width: 18),
              Expanded(child: day),
            ],
          )
        else ...[
          grid,
          const SizedBox(height: 10),
          day,
        ],
      ],
    );
  }

  Widget _mini(String t, Color c) => FittedBox(
    child: Text(
      t,
      style: TextStyle(
        fontSize: 11,
        height: 1.25,
        fontWeight: FontWeight.w600,
        color: c,
      ),
    ),
  );

  Widget _pill(String t, bool on, VoidCallback tap, {IconData? icon}) {
    final s = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(right: 7, top: 4, bottom: 4),
      child: Semantics(
        button: true,
        selected: on,
        child: Material(
          color: on ? s.onSurface : s.surfaceContainerLowest,
          shape: StadiumBorder(
            side: BorderSide(color: on ? s.onSurface : s.outlineVariant),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: tap,
            child: Padding(
              padding: EdgeInsets.only(left: 15, right: icon == null ? 15 : 10),
              child: Row(
                children: [
                  Text(
                    t,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: on ? s.surface : s.onSurfaceVariant,
                    ),
                  ),
                  if (icon != null)
                    Padding(
                      padding: const EdgeInsets.only(left: 3),
                      child: Icon(
                        icon,
                        size: 17,
                        color: on ? s.surface : s.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _pickCategory(List<ExpenseModel> rows) async {
    final sums = <ExpenseCategory, int>{};
    for (final e in rows) {
      sums[e.category] = (sums[e.category] ?? 0) + e.totalAmount;
    }
    if (sums.isEmpty) return showToast(context, '고를 분류가 없어요');
    final list = sums.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final c = await showModalBottomSheet<ExpenseCategory>(
      context: context,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(c).height * .7,
          ),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.only(bottom: 12),
            children: [
              for (final e in list)
                ListTile(
                  leading: CategoryIcon(e.key, size: 34),
                  title: Text(e.key.label),
                  trailing: Text(won(c, e.value)),
                  onTap: () => Navigator.pop(c, e.key),
                ),
            ],
          ),
        ),
      ),
    );
    if (c != null) setState(() => _category = c);
  }

  /// 찾는 중이었으면 닫고 true.
  bool closeSearch() {
    if (!_searching) return false;
    _closeSearch();
    return true;
  }

  void _closeSearch() => setState(() {
    _searching = false;
    _query.clear();
  });
}
