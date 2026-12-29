import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/expense_model.dart';
import '../providers/expense_provider.dart';
import '../widgets/ui.dart';
import 'add_expense_screen.dart';

class ExpenseDetailScreen extends StatelessWidget {
  final ExpenseModel expense;
  const ExpenseDetailScreen({super.key, required this.expense});

  @override
  Widget build(BuildContext context) {
    final x = context.watch<ExpenseProvider>();
    // 고친 뒤 돌아오면 새 내용을 보여 준다
    final e = x.all.where((r) => r.id == expense.id).firstOrNull ?? expense;
    final s = Theme.of(context).colorScheme;
    final income = e.category.isIncome;
    final photo = e.receiptImageUrl == null
        ? null
        : Image.memory(
            UriData.parse(e.receiptImageUrl!).contentAsBytes(),
            fit: BoxFit.cover,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => Container(
              height: 120,
              color: s.surfaceContainerHighest,
              child: const Center(child: Icon(Icons.broken_image_outlined)),
            ),
          );
    final same = x.all
        .where((r) => r.storeName == e.storeName && r.id != e.id)
        .toList();
    Widget row(String k, String v) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 84,
            child: Text(
              k,
              style: TextStyle(fontSize: 14, color: s.onSurfaceVariant),
            ),
          ),
          Expanded(
            child: Text(
              v,
              textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('내역'),
        actions: [
          IconButton(
            icon: const Icon(Icons.copy_rounded, size: 21),
            tooltip: '오늘 날짜로 복사',
            onPressed: () => pushPage(context, AddExpenseScreen(copyOf: e)),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline_rounded),
            tooltip: '삭제',
            onPressed: () => _del(context, e),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                child: CenterBox(
                  max: 560,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 12, 4, 20),
                        child: Column(
                          children: [
                            CategoryIcon(e.category, size: 56),
                            const SizedBox(height: 12),
                            Text(
                              e.storeName,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                won(
                                  context,
                                  e.totalAmount,
                                  sign: income ? '+' : '-',
                                ),
                                style: TextStyle(
                                  fontSize: 34,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -1.4,
                                  color: income ? incomeColor(context) : null,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Panel(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 6,
                        ),
                        child: Column(
                          children: [
                            row(
                              '날짜',
                              DateFormat(
                                'yyyy년 M월 d일 (E)',
                                'ko_KR',
                              ).format(e.date),
                            ),
                            row('분류', e.category.label),
                            row(income ? '받은 방법' : '결제수단', e.paymentMethod),
                            if ((e.memo ?? '').isNotEmpty) row('메모', e.memo!),
                          ],
                        ),
                      ),
                      if (e.items.isNotEmpty) ...[
                        const SectionTitle('산 것'),
                        Panel(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 6,
                          ),
                          child: Column(
                            children: [
                              for (final i in e.items)
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 7,
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          i.quantity > 1
                                              ? '${i.name} ×${i.quantity}'
                                              : i.name,
                                          style: const TextStyle(fontSize: 14),
                                        ),
                                      ),
                                      Text(
                                        won(context, i.price),
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                      if (photo != null) ...[
                        const SectionTitle('사진'),
                        Semantics(
                          button: true,
                          label: '사진 크게 보기',
                          child: GestureDetector(
                            onTap: () => _zoom(context, e.receiptImageUrl!),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(18),
                              child: SizedBox(
                                height: 220,
                                width: double.infinity,
                                child: photo,
                              ),
                            ),
                          ),
                        ),
                      ],
                      if (same.isNotEmpty) ...[
                        SectionTitle(
                          '여기서 모두',
                          note:
                              '${same.length + 1}번 ${won(context, same.fold(e.totalAmount, (a, r) => a + r.totalAmount))}',
                        ),
                        Panel(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Column(
                            children: [
                              for (final r in same.take(5))
                                ListTile(
                                  title: Text(
                                    DateFormat(
                                      'yyyy.M.d (E)',
                                      'ko_KR',
                                    ).format(r.date),
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w400,
                                    ),
                                  ),
                                  trailing: Text(
                                    won(context, r.totalAmount),
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  onTap: () => pushPage(
                                    context,
                                    ExpenseDetailScreen(expense: r),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: CenterBox(
                max: 560,
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () =>
                        pushPage(context, AddExpenseScreen(editingExpense: e)),
                    child: const Text('고치기'),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _zoom(BuildContext context, String url) => pushPage(
    context,
    Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
      ),
      body: InteractiveViewer(
        maxScale: 6,
        child: Center(child: Image.memory(UriData.parse(url).contentAsBytes())),
      ),
    ),
  );

  Future<void> _del(BuildContext context, ExpenseModel e) async {
    final x = context.read<ExpenseProvider>();
    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context);
    await x.deleteExpense(e);
    toastOn(messenger, '지웠어요', undo: () => x.addExpense(e));
  }
}
