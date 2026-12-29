import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/category_model.dart';
import '../models/recurring_model.dart';
import '../providers/book_provider.dart';
import '../services/calc.dart';
import '../widgets/ui.dart';
import 'add_expense_screen.dart';

Future<void> editRecurring(BuildContext context, RecurringModel? r) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _RecurringSheet(r),
    );

class RecurringScreen extends StatelessWidget {
  const RecurringScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final book = context.watch<BookProvider>();
    final s = Theme.of(context).colorScheme;
    final now = DateTime.now();
    final out = book.recurring.where((r) => !r.isIncome).toList();
    final inn = book.recurring.where((r) => r.isIncome).toList();
    final sum = out.where((r) => r.active).fold(0, (a, r) => a + r.amount);
    Widget list(List<RecurringModel> l) => Panel(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        children: [
          for (final r in l)
            Opacity(
              opacity: r.active ? 1 : .5,
              child: ListTile(
                leading: CategoryIcon(r.category),
                title: Text(
                  r.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  !r.active
                      ? '매달 ${r.day}일 · 멈춤'
                      : '매달 ${r.day}일 · 다음 ${r.next(now).month}월 ${r.next(now).day}일',
                ),
                trailing: Text(
                  won(context, r.amount, sign: r.isIncome ? '+' : '-'),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -.4,
                    color: r.isIncome ? incomeColor(context) : null,
                  ),
                ),
                onTap: () => editRecurring(context, r),
              ),
            ),
        ],
      ),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('반복 내역')),
      floatingActionButton: book.recurring.isEmpty
          ? null
          : FloatingActionButton.extended(
              heroTag: null,
              onPressed: () => editRecurring(context, null),
              icon: const Icon(Icons.add_rounded),
              label: const Text('추가'),
            ),
      body: SafeArea(
        child: CenterBox(
          max: 620,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
            children: [
              if (book.recurring.isEmpty)
                EmptyBox(
                  icon: Icons.event_repeat_rounded,
                  text: '매달 같은 날 저절로 적어 드려요',
                  sub: '월세, 통신비, 구독료, 월급',
                  action: '추가',
                  onAction: () => editRecurring(context, null),
                ),
              if (out.isNotEmpty) ...[
                SectionTitle('나가는 돈', note: '한 달 ${won(context, sum)}'),
                list(out),
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                  child: Text(
                    '1년이면 ${won(context, sum * 12)}',
                    style: TextStyle(fontSize: 13, color: s.onSurfaceVariant),
                  ),
                ),
              ],
              if (inn.isNotEmpty) ...[const SectionTitle('들어오는 돈'), list(inn)],
            ],
          ),
        ),
      ),
    );
  }
}

class _RecurringSheet extends StatefulWidget {
  final RecurringModel? r;
  const _RecurringSheet(this.r);

  @override
  State<_RecurringSheet> createState() => _RecurringSheetState();
}

class _RecurringSheetState extends State<_RecurringSheet> {
  late final _name = TextEditingController(text: widget.r?.name ?? '');
  late final _amount = TextEditingController(
    text: widget.r == null ? '' : comma(widget.r!.amount),
  );
  late ExpenseCategory _category =
      widget.r?.category ?? ExpenseCategory.housing;
  late int _day = widget.r?.day ?? DateTime.now().day;
  late String _pay = widget.r?.paymentMethod ?? '계좌이체';
  late bool _active = widget.r?.active ?? true;

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final income = _category.isIncome;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.r == null ? '반복 내역 추가' : '반복 내역 고치기',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 14),
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: false, label: Text('지출')),
                ButtonSegment(value: true, label: Text('수입')),
              ],
              selected: {income},
              onSelectionChanged: (v) => setState(
                () => _category = v.first
                    ? ExpenseCategory.salary
                    : ExpenseCategory.housing,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _name,
              decoration: InputDecoration(
                labelText: '이름',
                hintText: income ? '월급' : '월세',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _amount,
              keyboardType: TextInputType.number,
              inputFormatters: const [AmountFormatter()],
              decoration: const InputDecoration(
                labelText: '금액',
                suffixText: '원',
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int>(
                    initialValue: _day,
                    isExpanded: true,
                    menuMaxHeight: 320,
                    decoration: const InputDecoration(labelText: '매달'),
                    items: [
                      for (var i = 1; i <= 31; i++)
                        DropdownMenuItem(
                          value: i,
                          child: Text(i == 31 ? '말일' : '$i일'),
                        ),
                    ],
                    onChanged: (v) => setState(() => _day = v!),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _pay,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: income ? '받는 방법' : '결제수단',
                    ),
                    items: [
                      for (final p in {...kPayments, _pay})
                        DropdownMenuItem(value: p, child: Text(p)),
                    ],
                    onChanged: (v) => setState(() => _pay = v!),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<ExpenseCategory>(
              key: ValueKey(income),
              initialValue: _category,
              isExpanded: true,
              menuMaxHeight: 360,
              decoration: const InputDecoration(labelText: '분류'),
              items: [
                for (final c in ExpenseCategory.of(income: income))
                  DropdownMenuItem(value: c, child: Text(c.label)),
              ],
              onChanged: (v) => setState(() => _category = v!),
            ),
            if (widget.r != null)
              SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                value: _active,
                onChanged: (v) => setState(() => _active = v),
                title: const Text('저절로 적기'),
              ),
            const SizedBox(height: 14),
            Row(
              children: [
                if (widget.r != null) ...[
                  TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: Theme.of(context).colorScheme.error,
                      minimumSize: const Size(72, 48),
                    ),
                    onPressed: _delete,
                    child: const Text('삭제'),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: FilledButton(
                    onPressed: _save,
                    child: const Text('저장'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _delete() async {
    final book = context.read<BookProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final r = widget.r!;
    Navigator.pop(context);
    await book.deleteRecurring(r);
    toastOn(
      messenger,
      '지웠어요. 이미 적힌 내역은 그대로예요',
      undo: () => book.saveRecurring(r),
    );
  }

  Future<void> _save() async {
    final book = context.read<BookProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    final amount = evalAmount(_amount.text);
    final name = _name.text.trim();
    if (amount <= 0) {
      return showToast(context, '금액을 넣어 주세요', error: true);
    }
    final now = DateTime.now();
    final old = widget.r;
    // 새로 넣거나 멈췄다 다시 켜면 지난 날은 적지 않고 다음 날부터 적는다
    final fresh = old == null || (!old.active && _active);
    final r = RecurringModel(
      id: old?.id ?? '',
      name: name.isEmpty ? _category.label : name,
      amount: amount,
      category: _category,
      paymentMethod: _pay,
      day: _day,
      active: _active,
      last: fresh ? RecurringModel.startAfter(_day, now) : old.last,
    );
    await book.saveRecurring(r);
    final made = await book.recordDue();
    nav.pop();
    final n = r.next(now);
    toastOn(
      messenger,
      made.isNotEmpty
          ? '${made.first.storeName} ${comma(made.first.totalAmount)}원을 적었어요'
          : r.active
          ? '${n.month}월 ${n.day}일부터 저절로 적을게요'
          : '저장했어요',
    );
  }
}
