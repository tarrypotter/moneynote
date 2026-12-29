import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/category_model.dart';
import '../providers/book_provider.dart';
import '../providers/expense_provider.dart';
import '../services/calc.dart';
import '../widgets/ui.dart';
import 'add_expense_screen.dart';

class BudgetScreen extends StatefulWidget {
  const BudgetScreen({super.key});

  @override
  State<BudgetScreen> createState() => _BudgetScreenState();
}

class _BudgetScreenState extends State<BudgetScreen> {
  late final TextEditingController _total;
  final _cats = <ExpenseCategory, TextEditingController>{};

  @override
  void initState() {
    super.initState();
    final b = context.read<BookProvider>();
    String f(int v) => v == 0 ? '' : comma(v);
    _total = TextEditingController(text: f(b.budget));
    for (final c in ExpenseCategory.of(income: false)) {
      _cats[c] = TextEditingController(text: f(b.categoryBudgets[c] ?? 0));
    }
  }

  @override
  void dispose() {
    _total.dispose();
    for (final c in _cats.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final x = context.watch<ExpenseProvider>();
    final s = Theme.of(context).colorScheme;
    final now = DateTime.now();
    // 지난 석 달 평균
    final months = [
      for (var i = 1; i <= 3; i++) DateTime(now.year, now.month - i),
    ].where((m) => (x.summaryOf(m)?.totalAmount ?? 0) > 0).toList();
    int avg(int Function(DateTime) f) => months.isEmpty
        ? 0
        : months.fold(0, (a, m) => a + f(m)) ~/ months.length;
    final all = avg((m) => x.summaryOf(m)!.totalAmount);
    return Scaffold(
      appBar: AppBar(title: const Text('한 달 예산')),
      body: SafeArea(
        child: CenterBox(
          max: 560,
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                  children: [
                    TextField(
                      controller: _total,
                      keyboardType: TextInputType.number,
                      inputFormatters: const [AmountFormatter()],
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -.8,
                      ),
                      decoration: const InputDecoration(
                        labelText: '전체',
                        hintText: '0',
                        suffixText: '원',
                      ),
                    ),
                    if (all > 0)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                        child: Text(
                          months.length > 1
                              ? '지난 ${months.length}개월 평균은 ${comma(all)}원이에요'
                              : '지난 기록은 ${comma(all)}원이에요',
                          style: TextStyle(
                            fontSize: 13,
                            color: s.onSurfaceVariant,
                          ),
                        ),
                      ),
                    const SectionTitle('분류마다'),
                    for (final c in _cats.entries)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            CategoryIcon(c.key, size: 36),
                            const SizedBox(width: 11),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    c.key.label,
                                    style: const TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  () {
                                    final v = avg(
                                      (m) => x
                                          .summaryOf(m)!
                                          .getCategoryTotal(c.key),
                                    );
                                    return v == 0
                                        ? const SizedBox()
                                        : Text(
                                            '평균 ${comma(v)}원',
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              color: s.onSurfaceVariant,
                                            ),
                                          );
                                  }(),
                                ],
                              ),
                            ),
                            SizedBox(
                              width: 146,
                              child: TextField(
                                controller: c.value,
                                textAlign: TextAlign.right,
                                keyboardType: TextInputType.number,
                                inputFormatters: const [AmountFormatter()],
                                decoration: const InputDecoration(
                                  hintText: '0',
                                  suffixText: '원',
                                  isDense: true,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _save,
                    child: const Text('저장'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _save() async {
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    final total = evalAmount(_total.text);
    final cats = {
      for (final c in _cats.entries)
        if (evalAmount(c.value.text) > 0) c.key: evalAmount(c.value.text),
    };
    await context.read<BookProvider>().saveBudget(total, cats);
    nav.pop();
    toastOn(messenger, total == 0 && cats.isEmpty ? '예산을 비웠어요' : '예산을 저장했어요');
  }
}
