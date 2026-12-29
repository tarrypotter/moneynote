import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/category_model.dart';
import '../models/expense_model.dart';
import '../models/recurring_model.dart';
import '../providers/book_provider.dart';
import '../providers/expense_provider.dart';
import '../services/calc.dart';
import '../services/category_classifier_service.dart';
import '../services/local_store.dart';
import '../widgets/ui.dart';

const kPayments = ['카드', '현금', '간편결제', '계좌이체'];

/// 천 단위 쉼표를 넣고, + - × ÷ 셈도 받는다.
class AmountFormatter extends TextInputFormatter {
  const AmountFormatter();
  @override
  TextEditingValue formatEditUpdate(TextEditingValue old, TextEditingValue v) {
    final raw = v.text
        .replaceAll(RegExp(r'[xX*]'), '×')
        .replaceAll('/', '÷')
        .replaceAll(RegExp(r'[^\d+\-×÷]'), '');
    if (raw.length > 40) return old;
    if (RegExp(r'\d{11,}').hasMatch(raw)) return old;
    final text = raw
        .replaceFirst(RegExp(r'^[+\-×÷]+'), '')
        .replaceAllMapped(
          RegExp(r'[+\-×÷]{2,}'),
          (m) => m[0]![m[0]!.length - 1],
        )
        .replaceAllMapped(RegExp(r'\d+'), (m) => comma(int.parse(m[0]!)));
    final tail = v.text.length - v.selection.end;
    final at = (text.length - (v.selection.isValid ? tail : 0)).clamp(
      0,
      text.length,
    );
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: at),
    );
  }
}

class AddExpenseScreen extends StatefulWidget {
  final bool initialIsIncome;
  final ExpenseModel? editingExpense;
  final ExpenseModel? copyOf;
  final PlaceHint? hint;
  final DateTime? date;

  /// 노트에서 넘어올 때 채워 주는 값.
  final String? name;
  final int? amount;
  final String? memo;
  final String? payment;

  /// 적다가 나간 내용을 이어 적을 때.
  final ExpenseModel? draft;

  const AddExpenseScreen({
    super.key,
    this.initialIsIncome = false,
    this.editingExpense,
    this.copyOf,
    this.hint,
    this.date,
    this.name,
    this.amount,
    this.memo,
    this.payment,
    this.draft,
  });

  @override
  State<AddExpenseScreen> createState() => _AddExpenseScreenState();
}

class _AddExpenseScreenState extends State<AddExpenseScreen> {
  final _name = TextEditingController();
  final _amount = TextEditingController();
  final _memo = TextEditingController();
  final _amountFocus = FocusNode();
  final _nameFocus = FocusNode();
  late DateTime _date;
  late bool _income;
  late ExpenseCategory _category;
  String _pay = '카드';
  String? _photo;
  bool _picked = false; // 분류를 직접 골랐는지
  bool _monthly = false;
  bool _busy = false;
  bool _saved = false;
  late final String _first;
  late ScaffoldMessengerState _messenger;
  late NavigatorState _navigator;

  bool get _editing => widget.editingExpense != null;

  @override
  void initState() {
    super.initState();
    final e = widget.draft ?? widget.editingExpense ?? widget.copyOf;
    final h = widget.hint;
    if (e != null) {
      _income = e.category.isIncome;
      _name.text = e.storeName;
      if (e.totalAmount > 0) _amount.text = comma(e.totalAmount);
      _memo.text = e.memo ?? '';
      _date = _editing || widget.draft != null ? e.date : DateTime.now();
      _category = e.category;
      _pay = e.paymentMethod;
      _photo = widget.copyOf == null ? e.receiptImageUrl : null;
      _picked = true;
    } else {
      _income = widget.initialIsIncome;
      _date = widget.date ?? DateTime.now();
      _category = _income ? ExpenseCategory.salary : ExpenseCategory.food;
      final all = context.read<ExpenseProvider>().all;
      if (all.isNotEmpty) _pay = all.first.paymentMethod;
      if (h != null) {
        _name.text = h.name;
        _amount.text = comma(h.amount);
        _category = h.category;
        _pay = h.paymentMethod;
        _picked = true;
      }
      if (widget.name != null) _name.text = widget.name!;
      if (widget.amount != null) _amount.text = comma(widget.amount!);
      if (widget.memo != null) _memo.text = widget.memo!;
      if (widget.payment != null) _pay = widget.payment!;
      if (widget.name != null) _guess();
    }
    _first = widget.draft != null ? '' : _typed;
    _name.addListener(_onName);
    if (_amount.text.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _amountFocus.requestFocus(),
      );
    }
  }

  String get _typed =>
      [_name.text, _amount.text, _memo.text, _photo ?? ''].join('\n');

  ExpenseModel _model(int amount) {
    final old = widget.editingExpense;
    final name = _name.text.trim();
    return ExpenseModel(
      id: old?.id ?? '',
      userId: kLocalUserId,
      storeName: name,
      date: _date,
      totalAmount: amount,
      items: old?.items ?? widget.copyOf?.items ?? [],
      category: _category,
      paymentMethod: _pay,
      receiptImageUrl: _photo,
      createdAt: old?.createdAt,
      memo: _memo.text.trim().isEmpty ? null : _memo.text.trim(),
      type: _income ? 'income' : 'expense',
    );
  }

  /// 저장하지 않고 나가도 잠깐은 이어 적을 수 있다.
  void _left(bool didPop, Object? _) {
    if (!didPop || _saved || _typed == _first || _typed.trim().isEmpty) return;
    final d = _model(evalAmount(_amount.text));
    final old = widget.editingExpense;
    final nav = _navigator;
    toastOn(
      _messenger,
      old == null ? '적던 내용은 저장하지 않았어요' : '고친 내용은 저장하지 않았어요',
      undoLabel: '이어 적기',
      undo: () => nav.push(
        MaterialPageRoute<void>(
          builder: (_) => AddExpenseScreen(editingExpense: old, draft: d),
        ),
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _messenger = ScaffoldMessenger.of(context);
    _navigator = Navigator.of(context);
  }

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    _memo.dispose();
    _amountFocus.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  void _onName() => setState(_guess);

  void _guess() {
    if (_picked) return;
    final n = _name.text.trim();
    if (n.isEmpty) return;
    final c =
        context.read<ExpenseProvider>().categoryFor(n, income: _income) ??
        (_income
            ? null
            : CategoryClassifierService.classifyLocally(storeName: n));
    if (c != null) _category = c;
  }

  void _setIncome(bool v) {
    if (v == _income) return;
    setState(() {
      _income = v;
      _picked = false;
      _category = v ? ExpenseCategory.salary : ExpenseCategory.food;
      _guess();
    });
  }

  void _plus(int n) => setState(() {
    _amount.text = comma(evalAmount(_amount.text) + n);
    _amount.selection = TextSelection.collapsed(offset: _amount.text.length);
  });

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final x = context.watch<ExpenseProvider>();
    final value = evalAmount(_amount.text);
    final calc = RegExp(r'[+\-×÷]').hasMatch(_amount.text);
    final today = DateUtils.dateOnly(DateTime.now());
    final day = DateUtils.dateOnly(_date);
    final hints = _editing || widget.copyOf != null
        ? const <PlaceHint>[]
        : x.places(income: _income, query: _name.text);
    Widget label(String t) => Padding(
      padding: const EdgeInsets.fromLTRB(2, 20, 0, 8),
      child: Text(
        t,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: s.onSurfaceVariant,
        ),
      ),
    );

    final money = <Widget>[
      Builder(
        builder: (context) {
          final style = TextStyle(
            fontSize: _amount.text.length > 15 ? 23 : 34,
            fontWeight: FontWeight.w800,
            letterSpacing: -1.2,
            color: s.onSurface,
          );
          final empty = _amount.text.isEmpty;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _amountFocus.requestFocus,
            child: SizedBox(
              height: 64,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Flexible(
                    child: IntrinsicWidth(
                      child: TextField(
                        controller: _amount,
                        focusNode: _amountFocus,
                        keyboardType: TextInputType.number,
                        inputFormatters: const [AmountFormatter()],
                        textAlign: TextAlign.right,
                        textInputAction: TextInputAction.next,
                        onChanged: (_) => setState(() {}),
                        onSubmitted: (_) => _nameFocus.requestFocus(),
                        style: style,
                        decoration: InputDecoration(
                          hintText: '0',
                          hintStyle: style.copyWith(
                            color: s.outline.withValues(alpha: .5),
                          ),
                          filled: false,
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 8,
                          ),
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 3),
                  Text(
                    '원',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: empty
                          ? s.outline.withValues(alpha: .5)
                          : s.onSurface,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
      if (calc)
        Center(
          child: Text(
            '= ${comma(value)}원',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: s.primary,
            ),
          ),
        ),
      const SizedBox(height: 6),
      Center(
        child: Wrap(
          spacing: 6,
          runSpacing: 6,
          alignment: WrapAlignment.center,
          children: [
            for (final (n, t) in const [
              (1000, '+1천'),
              (5000, '+5천'),
              (10000, '+1만'),
              (50000, '+5만'),
            ])
              _chip(t, false, () => _plus(n)),
          ],
        ),
      ),
      label(_income ? '들어온 곳' : '쓴 곳'),
      TextField(
        controller: _name,
        focusNode: _nameFocus,
        textInputAction: TextInputAction.done,
        decoration: InputDecoration(hintText: _income ? '회사, 알바' : '가게 이름'),
      ),
      if (hints.isNotEmpty)
        SizedBox(
          height: 54,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.only(top: 8, bottom: 6),
            itemCount: hints.length,
            separatorBuilder: (_, _) => const SizedBox(width: 6),
            itemBuilder: (_, i) => _chip(hints[i].name, false, () {
              setState(() {
                _name.text = hints[i].name;
                _category = hints[i].category;
                _picked = true;
                _pay = hints[i].paymentMethod;
                if (evalAmount(_amount.text) == 0) {
                  _amount.text = comma(hints[i].amount);
                }
              });
              FocusScope.of(context).unfocus();
            }),
          ),
        ),
      label('날짜'),
      Row(
        children: [
          _chip(
            '오늘',
            day == today,
            () => setState(() => _date = DateTime.now()),
          ),
          const SizedBox(width: 6),
          _chip(
            '어제',
            day == DateTime(today.year, today.month, today.day - 1),
            () => setState(
              () => _date = DateTime.now().subtract(const Duration(days: 1)),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 44),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                foregroundColor: s.onSurface,
                backgroundColor: s.surfaceContainerLowest,
              ),
              onPressed: _pickDate,
              icon: Icon(
                Icons.calendar_today_rounded,
                size: 16,
                color: s.onSurfaceVariant,
              ),
              label: Text(
                DateFormat(
                  _date.year == today.year ? 'M월 d일 (E)' : 'yyyy.M.d (E)',
                  'ko_KR',
                ).format(_date),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'Pretendard',
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    ];

    final rest = <Widget>[
      label('분류'),
      LayoutBuilder(
        builder: (context, box) {
          final n = (box.maxWidth / 74).floor().clamp(4, 7);
          final w = box.maxWidth / n;
          return Wrap(
            runSpacing: 4,
            children: [
              for (final c in ExpenseCategory.of(income: _income))
                SizedBox(
                  width: w,
                  child: Semantics(
                    button: true,
                    selected: c == _category,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => setState(() {
                        _category = c;
                        _picked = true;
                      }),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          color: c == _category
                              ? s.surfaceContainerHighest
                              : null,
                        ),
                        child: Column(
                          children: [
                            CategoryIcon(c, filled: c == _category),
                            const SizedBox(height: 5),
                            Text(
                              c.label,
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.fade,
                              style: TextStyle(
                                fontSize: 12,
                                letterSpacing: -.5,
                                fontWeight: c == _category
                                    ? FontWeight.w700
                                    : FontWeight.w600,
                                color: c == _category
                                    ? s.onSurface
                                    : s.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
      label(_income ? '받은 방법' : '결제수단'),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final p in {...kPayments, _pay})
            _chip(p, p == _pay, () => setState(() => _pay = p)),
        ],
      ),
      label('메모'),
      TextField(controller: _memo, minLines: 1, maxLines: 5),
      const SizedBox(height: 14),
      _photoRow(s),
      if (!_editing) ...[
        const SizedBox(height: 10),
        Panel(
          padding: EdgeInsets.zero,
          child: SwitchListTile(
            value: _monthly,
            onChanged: (v) => setState(() => _monthly = v),
            title: Text('매달 ${_date.day}일에 저절로 적기'),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16),
          ),
        ),
      ],
    ];

    return PopScope(
      onPopInvokedWithResult: _left,
      child: Scaffold(
        appBar: AppBar(
          title: Text(_editing ? '내역 고치기' : '적기'),
          actions: [
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: false, label: Text('지출')),
                ButtonSegment(value: true, label: Text('수입')),
              ],
              selected: {_income},
              onSelectionChanged: (v) => _setIncome(v.first),
            ),
            const SizedBox(width: 16),
          ],
        ),
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, box) {
              final two = box.maxWidth >= kTwoCols;
              final side = sideSpace(box.maxWidth, max: two ? 900 : 560) + 20;
              Widget col(List<Widget> c) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: c,
              );
              return Column(
                children: [
                  Expanded(
                    child: ListView(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: EdgeInsets.fromLTRB(side, 4, side, 20),
                      children: two
                          ? [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(child: col(money)),
                                  const SizedBox(width: 28),
                                  Expanded(child: col(rest)),
                                ],
                              ),
                            ]
                          : [...money, ...rest],
                    ),
                  ),
                  Container(
                    decoration: BoxDecoration(
                      border: Border(top: BorderSide(color: s.outlineVariant)),
                    ),
                    padding: EdgeInsets.fromLTRB(side, 10, side, 12),
                    child: Row(
                      children: [
                        if (!_editing) ...[
                          FilledButton.tonal(
                            onPressed: _busy ? null : () => _save(more: true),
                            child: const Text('하나 더'),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Expanded(
                          child: FilledButton(
                            onPressed: _busy ? null : _save,
                            child: const Text('저장'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _chip(String t, bool on, VoidCallback tap) {
    final s = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: on,
      child: Material(
        color: on ? s.primaryContainer : s.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(13),
          side: BorderSide(color: on ? s.primaryContainer : s.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: tap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 40, minWidth: 48),
            padding: const EdgeInsets.symmetric(horizontal: 13),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Text(
                t,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: on ? s.onPrimaryContainer : s.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _photoRow(ColorScheme s) => Panel(
    padding: const EdgeInsets.all(12),
    onTap: _photo == null ? _pickPhoto : null,
    child: Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: _photo == null
              ? Container(
                  width: 44,
                  height: 44,
                  color: s.surfaceContainerHighest,
                  child: Icon(
                    Icons.add_a_photo_outlined,
                    size: 21,
                    color: s.onSurfaceVariant,
                  ),
                )
              : Image.memory(
                  UriData.parse(_photo!).contentAsBytes(),
                  width: 44,
                  height: 44,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            _photo == null ? '영수증 사진 붙이기' : '사진 1장',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
        ),
        if (_photo != null)
          TextButton(
            onPressed: () => setState(() => _photo = null),
            child: const Text('빼기'),
          ),
      ],
    ),
  );

  Future<void> _pickPhoto() async {
    try {
      final f = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1280,
        maxHeight: 1600,
        imageQuality: 75,
      );
      if (f == null) return;
      final bytes = await f.readAsBytes();
      final type = f.mimeType ?? 'image/jpeg';
      if (!mounted) return;
      setState(() => _photo = 'data:$type;base64,${base64Encode(bytes)}');
    } catch (_) {
      if (mounted) showToast(context, '사진을 읽지 못했어요', error: true);
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final p = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: _date.isBefore(DateTime(2015)) ? _date : DateTime(2015),
      lastDate: DateTime(now.year + 2, 12, 31),
    );
    if (p != null) setState(() => _date = p);
  }

  Future<void> _save({bool more = false}) async {
    final x = context.read<ExpenseProvider>();
    final book = context.read<BookProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final amount = evalAmount(_amount.text);
    if (amount <= 0) {
      _amountFocus.requestFocus();
      return showToast(context, '금액을 넣어 주세요', error: true);
    }
    final old = widget.editingExpense;
    var model = _model(amount);
    if (model.storeName.isEmpty) {
      model = model.copyWith(storeName: _category.label);
    }
    setState(() => _busy = true);
    if (old != null) {
      await x.updateExpense(model);
    } else {
      await x.addExpense(model);
      if (_monthly && x.error == null) {
        await book.saveRecurring(
          RecurringModel(
            id: '',
            name: model.storeName,
            amount: amount,
            category: _category,
            paymentMethod: _pay,
            day: _date.day,
            last: RecurringModel.startAfter(
              _date.day,
              DateTime.now(),
              written: _date,
            ),
          ),
        );
        await book.recordDue();
      }
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (x.error != null) {
      showToast(context, x.error!, error: true);
      x.clearError();
      return;
    }
    // 적은 달을 보여 준다
    x.changeMonth(_date);
    if (more) {
      showToast(context, '${model.storeName} ${comma(amount)}원 적었어요');
      setState(() {
        _name.clear();
        _amount.clear();
        _memo.clear();
        _photo = null;
        _picked = false;
        _monthly = false;
      });
      _amountFocus.requestFocus();
      return;
    }
    _saved = true;
    Navigator.pop(context, model);
    toastOn(
      messenger,
      old != null ? '고쳤어요' : _overText(x, book) ?? '${comma(amount)}원 적었어요',
      undo: old == null ? null : () => x.updateExpense(old),
    );
  }

  /// 방금 적은 것으로 예산을 넘었으면 알려 준다.
  String? _overText(ExpenseProvider x, BookProvider book) {
    if (_income || !x.isThisMonth) return null;
    final amount = evalAmount(_amount.text);
    final rows = x.expenses.where((e) => !e.category.isIncome);
    final limit = book.categoryBudgets[_category];
    if (limit != null) {
      final v = rows
          .where((e) => e.category == _category)
          .fold(0, (a, e) => a + e.totalAmount);
      if (v > limit && v - amount <= limit) {
        return '${_category.label} 예산을 ${comma(v - limit)}원 넘었어요';
      }
    }
    if (book.budget > 0) {
      final v = rows.fold(0, (a, e) => a + e.totalAmount);
      if (v > book.budget && v - amount <= book.budget) {
        return '이번 달 예산을 ${comma(v - book.budget)}원 넘었어요';
      }
    }
    return null;
  }
}
