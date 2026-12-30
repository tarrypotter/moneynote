import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/category_model.dart';
import '../models/expense_model.dart';
import '../providers/expense_provider.dart';
import '../widgets/charts.dart';
import '../widgets/expense_card.dart';
import '../widgets/ui.dart';
import 'expense_detail_screen.dart';
import 'home_screen.dart';

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

String _pct(double v) => v > 0 && v < .005 ? '1% 미만' : '${(v * 100).round()}%';

int _out(Iterable<ExpenseModel> l) =>
    l.where((e) => !e.category.isIncome).fold(0, (a, e) => a + e.totalAmount);
int _in(Iterable<ExpenseModel> l) =>
    l.where((e) => e.category.isIncome).fold(0, (a, e) => a + e.totalAmount);

List<MapEntry<K, int>> _sum<K>(
  Iterable<ExpenseModel> l,
  K Function(ExpenseModel) key,
) {
  final m = <K, int>{};
  for (final e in l) {
    m[key(e)] = (m[key(e)] ?? 0) + e.totalAmount;
  }
  return m.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
}

class _StatsScreenState extends State<StatsScreen> {
  bool _year = false;
  int? _y;

  @override
  Widget build(BuildContext context) {
    final x = context.watch<ExpenseProvider>();
    final y = _y ?? x.selectedMonth.year;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        titleSpacing: 20,
        title: const Text('통계'),
        actions: [
          SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: false, label: Text('한 달')),
              ButtonSegment(value: true, label: Text('한 해')),
            ],
            selected: {_year},
            onSelectionChanged: (v) => setState(() {
              _year = v.first;
              _y = null;
            }),
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: MonthSwipe(
        onMove: _year ? (by) => setState(() => _y = y + by) : null,
        child: LayoutBuilder(
          builder: (context, box) {
            final (left, right) = _year ? _yearly(x, y) : _monthly(x);
            final two = box.maxWidth >= kTwoCols && right.isNotEmpty;
            Widget col(List<Widget> c) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: c,
            );
            return ListView(
              padding: EdgeInsets.fromLTRB(
                sideSpace(box.maxWidth) + 16,
                4,
                sideSpace(box.maxWidth) + 16,
                endSpace(context),
              ),
              children: [
                Transform.translate(
                  offset: const Offset(-10, 0),
                  child: _year
                      ? Row(
                          children: [
                            IconButton(
                              icon: const Icon(Icons.chevron_left_rounded),
                              tooltip: '이전 해',
                              onPressed: () => setState(() => _y = y - 1),
                            ),
                            Text(
                              '$y년',
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.chevron_right_rounded),
                              tooltip: '다음 해',
                              onPressed: () => setState(() => _y = y + 1),
                            ),
                          ],
                        )
                      : const MonthBar(),
                ),
                if (two)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: col(left)),
                      const SizedBox(width: 18),
                      Expanded(child: col(right)),
                    ],
                  )
                else
                  col([...left, ...right]),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _none(String t) => Padding(
    padding: const EdgeInsets.only(top: 40),
    child: EmptyBox(icon: Icons.bar_chart_rounded, text: t),
  );

  (List<Widget>, List<Widget>) _monthly(ExpenseProvider x) {
    final m = x.selectedMonth;
    final now = DateTime.now();
    final rows = x.expenses;
    final months = [
      for (var i = 11; i >= 0; i--) DateTime(m.year, m.month - i),
    ];
    if (months.every((d) => x.inMonth(d).isEmpty)) {
      return ([_none('보여 줄 기록이 없어요')], []);
    }
    final outs = rows.where((e) => !e.category.isIncome).toList();
    final total = _out(rows), income = _in(rows);
    final days = x.isThisMonth ? now.day : DateTime(m.year, m.month + 1, 0).day;
    final prev = x
        .inMonth(DateTime(m.year, m.month - 1))
        .where((e) => !x.isThisMonth || e.date.day <= now.day);
    final before = {
      for (final e in _sum(
        prev.where((e) => !e.category.isIncome),
        (e) => e.category,
      ))
        e.key: e.value,
    };
    final byDay = _sum(outs, (e) => e.date.day);
    final future = m.isAfter(now);
    final free = future ? 0 : days - byDay.where((e) => e.key <= days).length;
    // 최근 석 달의 요일 평균
    final week = List<double>.filled(7, 0), cnt = List<int>.filled(7, 0);
    for (var i = 0; i < 3; i++) {
      final d = DateTime(m.year, m.month - i);
      final l = x.inMonth(d);
      if (_out(l) == 0) continue;
      for (final e in l) {
        if (!e.category.isIncome) week[e.date.weekday - 1] += e.totalAmount;
      }
      final end = DateTime(d.year, d.month + 1, 0).day;
      for (var k = 1; k <= end; k++) {
        final day = DateTime(d.year, d.month, k);
        if (!day.isAfter(now)) cnt[day.weekday - 1]++;
      }
    }
    final avg = [
      for (var i = 0; i < 7; i++) cnt[i] == 0 ? 0.0 : week[i] / cnt[i],
    ];
    final top = avg.reduce((a, b) => a > b ? a : b);
    final big = ([
      ...outs,
    ]..sort((a, b) => b.totalAmount - a.totalAmount)).take(5).toList();
    final pays = _sum(outs, (e) => e.paymentMethod);

    return (
      [
        SectionTitle(
          '어디에 썼을까',
          note: before.isEmpty || total == 0
              ? null
              : x.isThisMonth
              ? '지난달 이맘때와 비교'
              : '지난달과 비교',
        ),
        ..._where(outs, total, before),
      ],
      [
        const SectionTitle('열두 달'),
        Panel(child: _bars(x, months, m)),
        const SizedBox(height: 10),
        _tiles([
          ('하루 평균', won(context, total / days), '$days일 기준'),
          ('안 쓴 날', '$free일', '$days일 중'),
          (
            '가장 많이 쓴 날',
            byDay.isEmpty ? '없음' : won(context, byDay.first.value),
            byDay.isEmpty ? '' : '${m.month}월 ${byDay.first.key}일',
          ),
          (
            income >= total ? '남긴 돈' : '모자란 돈',
            won(context, (income - total).abs()),
            income == 0
                ? ''
                : '수입의 ${((income - total).abs() / income * 100).round()}%',
          ),
        ]),
        if (top > 0) ...[
          const SectionTitle('요일마다', note: '석 달 평균'),
          Panel(
            child: BarsChart(
              single: true,
              height: 96,
              bars: [
                for (final (i, d) in [
                  '월',
                  '화',
                  '수',
                  '목',
                  '금',
                  '토',
                  '일',
                ].indexed)
                  BarData(
                    d,
                    0,
                    avg[i],
                    on: avg[i] == top,
                    spoken: '$d요일 평균 ${comma(avg[i])}원',
                  ),
              ],
            ),
          ),
        ],
        if (big.isNotEmpty) ...[
          const SectionTitle('큰 지출'),
          Panel(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                for (final e in big)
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
        if (pays.length > 1) ...[
          const SectionTitle('결제수단'),
          Panel(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
            child: Column(
              children: [
                for (final p in pays) _line(p.key, won(context, p.value)),
              ],
            ),
          ),
        ],
      ],
    );
  }

  (List<Widget>, List<Widget>) _yearly(ExpenseProvider x, int y) {
    final months = [for (var i = 1; i <= 12; i++) DateTime(y, i)];
    final rows = [for (final d in months) ...x.inMonth(d)];
    if (rows.isEmpty) return ([_none('$y년 기록이 없어요')], []);
    final now = DateTime.now();
    final outs = rows.where((e) => !e.category.isIncome).toList();
    final total = _out(rows), income = _in(rows);
    final used =
        months
            .where((d) => !d.isAfter(now) && _out(x.inMonth(d)) > 0)
            .map((d) => MapEntry(d.month, _out(x.inMonth(d))))
            .toList()
          ..sort((a, b) => b.value.compareTo(a.value));
    final last = x.all.where(
      (e) =>
          e.date.year == y - 1 &&
          !e.category.isIncome &&
          (y != now.year ||
              !DateTime(y, e.date.month, e.date.day).isAfter(now)),
    );
    final before = {
      for (final e in _sum(last, (e) => e.category)) e.key: e.value,
    };
    final places = _sum(outs, (e) => e.storeName);
    final times = <String, int>{};
    for (final e in outs) {
      times[e.storeName] = (times[e.storeName] ?? 0) + 1;
    }
    final often = places
        .where((p) => p.key.isNotEmpty && times[p.key]! > 1)
        .take(6)
        .toList();
    return (
      [
        const SizedBox(height: 4),
        Panel(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Column(
            children: [
              _line('들어온 돈', won(context, income), color: incomeColor(context)),
              _line('쓴 돈', won(context, total)),
              const Divider(height: 9),
              _line(
                income >= total ? '남긴 돈' : '모자란 돈',
                won(context, (income - total).abs()),
                big: true,
                color: income < total
                    ? Theme.of(context).colorScheme.error
                    : null,
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Panel(child: _bars(x, months, DateTime(now.year, now.month))),
        const SizedBox(height: 10),
        if (used.isNotEmpty)
          _tiles([
            (
              '한 달 평균',
              won(context, used.fold(0, (a, e) => a + e.value) / used.length),
              '${used.length}달 기준',
            ),
            (
              '남긴 비율',
              income == 0
                  ? '없음'
                  : '${((income - total) / income * 100).round()}%',
              '수입에서',
            ),
            if (used.length > 1) ...[
              (
                '가장 많이 쓴 달',
                '${used.first.key}월',
                won(context, used.first.value),
              ),
              ('가장 적게 쓴 달', '${used.last.key}월', won(context, used.last.value)),
            ],
          ]),
        if (often.isNotEmpty) ...[
          const SectionTitle('자주 간 곳'),
          Panel(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                for (final p in often)
                  InkWell(
                    onTap: () => HomeScreen.of(context).openList(query: p.key),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: _line(
                        '${p.key} · ${times[p.key]}번',
                        won(context, p.value),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
      [
        SectionTitle(
          '어디에 썼을까',
          note: before.isEmpty
              ? null
              : y == now.year
              ? '작년 이맘때와 비교'
              : '작년과 비교',
        ),
        ..._where(outs, total, before, year: true),
      ],
    );
  }

  Widget _bars(ExpenseProvider x, List<DateTime> months, DateTime on) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      BarsChart(
        bars: [
          for (final d in months)
            BarData(
              '${d.month}',
              _in(x.inMonth(d)).toDouble(),
              _out(x.inMonth(d)).toDouble(),
              on: d == on,
              spoken:
                  '${d.year}년 ${d.month}월 수입 ${comma(_in(x.inMonth(d)))}원 지출 ${comma(_out(x.inMonth(d)))}원',
              onTap: () {
                x.changeMonth(d);
                setState(() => _year = false);
              },
            ),
        ],
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          _dot(Theme.of(context).colorScheme.primary, '수입'),
          const SizedBox(width: 14),
          _dot(BarsChart.outColor, '지출'),
        ],
      ),
    ],
  );

  Widget _dot(Color c, String t) => Row(
    children: [
      Container(
        width: 9,
        height: 9,
        decoration: BoxDecoration(
          color: c,
          borderRadius: BorderRadius.circular(3),
        ),
      ),
      const SizedBox(width: 6),
      Text(
        t,
        style: TextStyle(
          fontSize: 12.5,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    ],
  );

  List<Widget> _where(
    List<ExpenseModel> outs,
    int total,
    Map<ExpenseCategory, int> before, {
    bool year = false,
  }) {
    final s = Theme.of(context).colorScheme;
    if (total == 0) {
      return [
        Panel(
          child: Center(
            child: EmptyBox(
              icon: Icons.shopping_bag_outlined,
              text: '쓴 돈이 없어요',
            ),
          ),
        ),
      ];
    }
    final cats = _sum(outs, (e) => e.category);
    final rest = cats.skip(5).fold(0, (a, e) => a + e.value);
    final parts = [
      for (final c in cats.take(5))
        (catColor(context, c.key), c.value.toDouble(), c.key.label),
      if (rest > 0) (s.outline, rest.toDouble(), '나머지'),
    ];
    return [
      Panel(
        child: LayoutBuilder(
          builder: (context, box) => Row(
            children: [
              Donut(
                size: box.maxWidth < 290 ? 124 : 150,
                parts: [for (final p in parts) (p.$1, p.$2)],
                center: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '쓴 돈',
                      style: TextStyle(fontSize: 12, color: s.outline),
                    ),
                    Text(
                      wonShort(context, total),
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -.7,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: box.maxWidth < 290 ? 12 : 20),
              Expanded(
                child: Column(
                  children: [
                    for (final p in parts)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Container(
                              width: 9,
                              height: 9,
                              decoration: BoxDecoration(
                                color: p.$1,
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                p.$3,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            Text(
                              _pct(p.$2 / total),
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 10),
      Panel(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          children: [
            for (final c in cats)
              () {
                final was = before[c.key] ?? 0;
                final diff = c.value - was;
                return InkWell(
                  onTap: () => year
                      ? HomeScreen.of(context).openList(query: c.key.label)
                      : HomeScreen.of(context).openList(category: c.key),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 9,
                    ),
                    child: Row(
                      children: [
                        CategoryIcon(c.key),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                c.key.label,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                '${_pct(c.value / total)} · ${outs.where((e) => e.category == c.key).length}건',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: s.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              won(context, c.value),
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -.4,
                              ),
                            ),
                            if (was > 0 && diff != 0)
                              Text(
                                won(
                                  context,
                                  diff.abs(),
                                  sign: diff > 0 ? '+' : '-',
                                ),
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: diff > 0
                                      ? s.error
                                      : incomeColor(context),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }(),
          ],
        ),
      ),
    ];
  }

  Widget _line(String k, String v, {bool big = false, Color? color}) =>
      ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 40),
        child: Row(
          children: [
            Expanded(
              child: Text(
                k,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: big ? FontWeight.w700 : FontWeight.w400,
                  color: big
                      ? null
                      : Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              v,
              style: TextStyle(
                fontSize: big ? 18 : 14.5,
                fontWeight: big ? FontWeight.w800 : FontWeight.w700,
                letterSpacing: -.4,
                color: color,
              ),
            ),
          ],
        ),
      );

  Widget _tiles(List<(String, String, String)> t) {
    final s = Theme.of(context).colorScheme;
    Widget one((String, String, String) d) => Expanded(
      child: Panel(
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              d.$1,
              style: TextStyle(fontSize: 12.5, color: s.onSurfaceVariant),
            ),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                d.$2,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -.7,
                ),
              ),
            ),
            Text(
              d.$3.isEmpty ? ' ' : d.$3,
              style: TextStyle(fontSize: 12, color: s.outline),
            ),
          ],
        ),
      ),
    );
    return Column(
      children: [
        for (var i = 0; i < t.length; i += 2)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 8),
            child: Row(
              children: [
                one(t[i]),
                const SizedBox(width: 8),
                if (i + 1 < t.length) one(t[i + 1]) else const Spacer(),
              ],
            ),
          ),
      ],
    );
  }
}
