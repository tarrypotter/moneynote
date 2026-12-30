import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/expense_model.dart';
import '../providers/book_provider.dart';
import '../providers/expense_provider.dart';
import '../providers/note_provider.dart';
import '../services/backup_file.dart';
import '../services/note_math.dart';
import '../widgets/charts.dart';
import '../widgets/expense_card.dart';
import '../widgets/ui.dart';
import 'add_expense_screen.dart';
import 'budget_screen.dart';
import 'expense_detail_screen.dart';
import 'home_screen.dart';
import 'note_editor_screen.dart';
import 'receipt_scan_screen.dart';
import 'recurring_screen.dart';
import 'settings_screen.dart';

class Dashboard extends StatelessWidget {
  const Dashboard({super.key});

  @override
  Widget build(BuildContext context) {
    final x = context.watch<ExpenseProvider>();
    final book = context.watch<BookProvider>();
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        titleSpacing: 20,
        title: const Text('MoneyNote'),
        actions: [
          IconButton(
            icon: const Icon(Icons.document_scanner_outlined),
            tooltip: '영수증 읽기',
            onPressed: () => pushPage(context, const ReceiptScanScreen()),
          ),
          IconButton(
            icon: Icon(
              book.hide
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
            ),
            tooltip: book.hide ? '금액 보이기' : '금액 가리기',
            onPressed: book.toggleHide,
          ),
          IconButton(
            icon: const Icon(Icons.tune_rounded),
            tooltip: '설정',
            onPressed: () => pushPage(context, const SettingsScreen()),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: MonthSwipe(
        child: LayoutBuilder(
          builder: (context, box) {
            final two = box.maxWidth >= kTwoCols;
            final empty = x.loaded && x.all.isEmpty;
            final left = <Widget>[
              const _Hero(),
              const _Quick(),
              const _Upcoming(),
              const _BackupHint(),
            ];
            final right = <Widget>[
              if (empty)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Panel(
                    child: Center(
                      child: EmptyBox(
                        icon: Icons.edit_note_rounded,
                        text: '첫 기록을 적어 보세요',
                        sub: '이름과 금액만 넣으면 돼요',
                        action: '적기',
                        onAction: () =>
                            pushPage(context, const AddExpenseScreen()),
                      ),
                    ),
                  ),
                )
              else
                const _Budget(),
              const _Recent(),
              const _Pinned(),
            ];
            return ListView(
              padding: EdgeInsets.fromLTRB(
                sideSpace(box.maxWidth) + 16,
                0,
                sideSpace(box.maxWidth) + 16,
                endSpace(context),
              ),
              children: [
                Transform.translate(
                  offset: const Offset(-10, 0),
                  child: const MonthBar(),
                ),
                if (two)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: _Col(left)),
                      const SizedBox(width: 18),
                      Expanded(child: _Col(right)),
                    ],
                  )
                else ...[
                  left[0],
                  left[1],
                  right[0],
                  left[2],
                  right[1],
                  right[2],
                  left[3],
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Col extends StatelessWidget {
  final List<Widget> children;
  const _Col(this.children);
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: children,
  );
}

List<double> _cumulative(List<ExpenseModel> rows, int days) {
  final d = List<double>.filled(days, 0);
  for (final e in rows) {
    if (e.category.isIncome) continue;
    d[math.min(e.date.day, days) - 1] += e.totalAmount;
  }
  for (var i = 1; i < days; i++) {
    d[i] += d[i - 1];
  }
  return d;
}

class _Hero extends StatelessWidget {
  const _Hero();

  @override
  Widget build(BuildContext context) {
    final x = context.watch<ExpenseProvider>();
    final m = x.selectedMonth;
    final prev = DateTime(m.year, m.month - 1);
    final days = DateTime(m.year, m.month + 1, 0).day;
    final prevDays = DateTime(prev.year, prev.month + 1, 0).day;
    final now = DateTime.now();
    final sum = x.monthlySummary;
    final out = sum?.totalAmount ?? 0;
    final inn = sum?.totalIncome ?? 0;
    final upto = x.isThisMonth ? now.day : days;
    final a = _cumulative(x.expenses, days);
    final b = _cumulative(x.inMonth(prev), prevDays);
    final before = b[math.min(upto, prevDays) - 1];
    final diff = a[upto - 1] - before;
    const soft = Color(0xCCFFFFFF);
    Widget stat(String k, num v) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(k, style: const TextStyle(fontSize: 12.5, color: soft)),
          const SizedBox(height: 1),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              won(context, v),
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                letterSpacing: -.5,
                color: v < 0 ? const Color(0xFFFFC2BC) : Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF3A2F68) : const Color(0xFF4A3988),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            x.isThisMonth ? '이번 달 쓴 돈' : '${m.month}월 쓴 돈',
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: soft,
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              won(context, out),
              style: const TextStyle(
                fontSize: 34,
                height: 1.2,
                fontWeight: FontWeight.w800,
                letterSpacing: -1.6,
                color: Colors.white,
              ),
            ),
          ),
          if (before > 0)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                diff == 0
                    ? '지난달 이맘때와 같아요'
                    : '지난달 이맘때보다 ${won(context, diff.abs())} ${diff > 0 ? '더' : '덜'} 썼어요',
                style: const TextStyle(fontSize: 13.5, color: soft),
              ),
            ),
          if (a.last > 0 || b.last > 0) ...[
            const SizedBox(height: 10),
            ExcludeSemantics(
              child: PaceLine(
                now: a.sublist(0, upto),
                before: b,
                days: math.max(days, prevDays),
              ),
            ),
          ],
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Divider(color: Color(0x2EFFFFFF)),
          ),
          Row(
            children: [
              stat('들어온 돈', inn),
              const SizedBox(width: 12),
              stat('남은 돈', inn - out),
              const SizedBox(width: 12),
              stat('하루 평균', out / upto),
            ],
          ),
        ],
      ),
    );
  }
}

/// 자주 적는 것. 누르면 채워진 채로 열린다.
class _Quick extends StatelessWidget {
  const _Quick();

  @override
  Widget build(BuildContext context) {
    final x = context.watch<ExpenseProvider>();
    final rows = x.places(income: false);
    if (rows.isEmpty) return const SizedBox(height: 4);
    final s = Theme.of(context).colorScheme;
    return SizedBox(
      height: 62,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(vertical: 10),
        itemCount: rows.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final r = rows[i];
          return ActionChip(
            avatar: Icon(
              r.category.icon,
              size: 17,
              color: catColor(context, r.category),
            ),
            label: Text('${r.name} ${wonShort(context, r.amount)}'),
            labelStyle: TextStyle(
              fontFamily: 'Pretendard',
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: s.onSurface,
            ),
            backgroundColor: s.surfaceContainerLowest,
            side: BorderSide(color: s.outlineVariant),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            onPressed: () => pushPage(context, AddExpenseScreen(hint: r)),
          );
        },
      ),
    );
  }
}

class _Budget extends StatelessWidget {
  const _Budget();

  @override
  Widget build(BuildContext context) {
    final x = context.watch<ExpenseProvider>();
    final book = context.watch<BookProvider>();
    final s = Theme.of(context).colorScheme;
    void open() => pushPage(context, const BudgetScreen());
    if (book.budget == 0 && book.categoryBudgets.isEmpty) {
      if (!x.isThisMonth) return const SizedBox();
      return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Panel(
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
          onTap: open,
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: s.primaryContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(Icons.speed_rounded, color: s.primary, size: 21),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  '한 달 예산 정하기',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: s.outline),
            ],
          ),
        ),
      );
    }
    final now = DateTime.now();
    final m = x.selectedMonth;
    final days = DateTime(m.year, m.month + 1, 0).day;
    final sum = x.monthlySummary;
    final spent = sum?.totalAmount ?? 0;
    final left = book.budget - spent;
    final today = x.expenses
        .where((e) => !e.category.isIncome && e.date.day == now.day)
        .fold(0, (a, e) => a + e.totalAmount);
    // 이번 달에 아직 적히지 않은 반복 지출은 미리 뺀다
    final planned = !x.isThisMonth
        ? 0
        : book.recurring
              .where((r) {
                final n = r.next(now);
                return r.active &&
                    !r.isIncome &&
                    n.year == now.year &&
                    n.month == now.month;
              })
              .fold(0, (a, r) => a + r.amount);
    final can = (left - planned + today) ~/ (days - now.day + 1) - today;
    final pace = now.day / days;
    final used = book.budget == 0 ? 0.0 : spent / book.budget;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle('예산', action: '바꾸기', onAction: open),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (book.budget > 0) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            left < 0 ? '예산보다 더 쓴 돈' : '남은 예산',
                            style: TextStyle(
                              fontSize: 13,
                              color: s.onSurfaceVariant,
                            ),
                          ),
                          Text(
                            won(context, left.abs()),
                            style: TextStyle(
                              fontSize: 23,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -.9,
                              color: left < 0 ? s.error : s.onSurface,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '${(used * 100).round()}% 썼어요',
                      style: TextStyle(fontSize: 13, color: s.onSurfaceVariant),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Gauge(
                  value: used,
                  mark: x.isThisMonth ? pace : null,
                  color: left < 0
                      ? s.error
                      : x.isThisMonth && used > pace + .08
                      ? const Color(0xFFD69A2D)
                      : s.primary,
                ),
                if (x.isThisMonth && left >= 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      left - planned <= 0
                          ? '남은 반복 지출을 빼면 여유가 없어요'
                          : can >= 0
                          ? '오늘은 ${won(context, can)}까지 괜찮아요'
                          : '오늘 하루치보다 ${won(context, -can)} 더 썼어요',
                      style: TextStyle(fontSize: 13, color: s.onSurfaceVariant),
                    ),
                  ),
              ],
              for (final c in book.categoryBudgets.entries)
                () {
                  final v = sum?.getCategoryTotal(c.key) ?? 0;
                  final over = v > c.value;
                  return Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Row(
                      children: [
                        CategoryIcon(c.key, size: 32),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      c.key.label,
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    over
                                        ? '${won(context, v - c.value)} 넘음'
                                        : '${won(context, c.value - v)} 남음',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: over
                                          ? FontWeight.w700
                                          : FontWeight.w400,
                                      color: over
                                          ? s.error
                                          : s.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Gauge(
                                value: v / c.value,
                                height: 6,
                                color: over
                                    ? s.error
                                    : catColor(context, c.key),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }(),
            ],
          ),
        ),
      ],
    );
  }
}

class _Upcoming extends StatelessWidget {
  const _Upcoming();

  @override
  Widget build(BuildContext context) {
    final book = context.watch<BookProvider>();
    final x = context.watch<ExpenseProvider>();
    if (!x.isThisMonth) return const SizedBox();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final rows = [
      for (final r in book.recurring)
        if (r.active) (r, r.next(now)),
    ]..sort((a, b) => a.$2.compareTo(b.$2));
    final soon = rows
        .where((r) => r.$2.difference(today).inDays <= 7)
        .take(4)
        .toList();
    if (soon.isEmpty) return const SizedBox();
    final s = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          '곧 적힐 반복 내역',
          action: '모두',
          onAction: () => pushPage(context, const RecurringScreen()),
        ),
        Panel(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              for (final (r, d) in soon)
                ListTile(
                  leading: CategoryIcon(r.category),
                  title: Text(r.name),
                  subtitle: Text('${d.month}월 ${d.day}일'),
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        won(context, r.amount, sign: r.isIncome ? '+' : '-'),
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: r.isIncome ? incomeColor(context) : null,
                        ),
                      ),
                      Text(
                        'D-${d.difference(today).inDays}',
                        style: TextStyle(fontSize: 12, color: s.outline),
                      ),
                    ],
                  ),
                  onTap: () => editRecurring(context, r),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Recent extends StatelessWidget {
  const _Recent();

  @override
  Widget build(BuildContext context) {
    final x = context.watch<ExpenseProvider>();
    if (x.all.isEmpty) return const SizedBox();
    final rows = x.expenses.take(6).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          '최근 내역',
          action: '모두 보기',
          onAction: () => HomeScreen.of(context).goTab(1),
        ),
        Panel(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: rows.isEmpty
              ? Center(
                  child: EmptyBox(
                    icon: Icons.receipt_long_rounded,
                    text: '${x.selectedMonth.month}월 내역이 없어요',
                  ),
                )
              : Column(
                  children: [
                    for (final e in rows)
                      ExpenseTile(
                        expense: e,
                        showDate: true,
                        onTap: () =>
                            pushPage(context, ExpenseDetailScreen(expense: e)),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

/// 고정한 노트.
class _Pinned extends StatelessWidget {
  const _Pinned();

  @override
  Widget build(BuildContext context) {
    final rows = context
        .watch<NoteProvider>()
        .notes
        .where((n) => n.pinned)
        .take(3)
        .toList();
    if (rows.isEmpty) return const SizedBox();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          '고정한 노트',
          action: '모두 보기',
          onAction: () => HomeScreen.of(context).goTab(3),
        ),
        Panel(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              for (final n in rows)
                () {
                  final sum = sumNote(n.content);
                  return ListTile(
                    leading: const Icon(Icons.push_pin_outlined, size: 21),
                    title: Text(
                      n.title.isEmpty ? n.content.split('\n').first : n.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: sum.count == 0
                        ? null
                        : Text(
                            won(context, sum.total),
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                    onTap: () => pushPage(context, NoteEditorScreen(note: n)),
                  );
                }(),
            ],
          ),
        ),
      ],
    );
  }
}

class _BackupHint extends StatelessWidget {
  const _BackupHint();

  @override
  Widget build(BuildContext context) {
    final x = context.watch<ExpenseProvider>();
    final book = context.watch<BookProvider>();
    final last = book.lastBackup;
    final old = last == null || DateTime.now().difference(last).inDays >= 45;
    if (x.all.length < 30 || !old) return const SizedBox();
    final s = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Panel(
        padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
        child: Row(
          children: [
            Expanded(
              child: Text(
                last == null
                    ? '아직 백업한 적이 없어요'
                    : '백업한 지 ${DateTime.now().difference(last).inDays}일 됐어요',
                style: TextStyle(fontSize: 14, color: s.onSurfaceVariant),
              ),
            ),
            TextButton(
              onPressed: () => exportBackupFile(context),
              child: const Text('백업'),
            ),
          ],
        ),
      ),
    );
  }
}
