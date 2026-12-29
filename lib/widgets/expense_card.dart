import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/expense_model.dart';
import 'ui.dart';

/// 내역 한 줄.
class ExpenseTile extends StatelessWidget {
  final ExpenseModel expense;
  final VoidCallback? onTap;
  final bool showDate;

  const ExpenseTile({
    super.key,
    required this.expense,
    this.onTap,
    this.showDate = false,
  });

  @override
  Widget build(BuildContext context) {
    final e = expense;
    final s = Theme.of(context).colorScheme;
    final income = e.category.isIncome;
    final sub = [
      if (showDate) DateFormat('M.d').format(e.date),
      e.category.label,
      e.paymentMethod,
      if ((e.memo ?? '').isNotEmpty) e.memo!.replaceAll('\n', ' '),
    ].join(' · ');
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        child: Row(
          children: [
            CategoryIcon(e.category),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          e.storeName.isEmpty ? e.category.label : e.storeName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -.3,
                          ),
                        ),
                      ),
                      if (e.receiptImageUrl != null)
                        Padding(
                          padding: const EdgeInsets.only(left: 5),
                          child: Icon(
                            Icons.image_outlined,
                            size: 15,
                            color: s.outline,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    sub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, color: s.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(
              won(context, e.totalAmount, sign: income ? '+' : '-'),
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                letterSpacing: -.4,
                color: income ? incomeColor(context) : s.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 하루치 머리 줄: 오늘, 어제, 12월 24일 (목)
class DayHeader extends StatelessWidget {
  final DateTime day;
  final List<ExpenseModel> rows;
  const DayHeader({super.key, required this.day, required this.rows});

  static String name(DateTime d) {
    final n = DateTime.now();
    final diff = DateTime(
      n.year,
      n.month,
      n.day,
    ).difference(DateTime(d.year, d.month, d.day)).inHours;
    if (diff == 0) return '오늘';
    if (diff > 0 && diff <= 25) return '어제';
    return DateFormat(
      d.year == n.year ? 'M월 d일 (E)' : 'yyyy년 M월 d일 (E)',
      'ko_KR',
    ).format(d);
  }

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final out = rows
        .where((e) => !e.category.isIncome)
        .fold(0, (a, e) => a + e.totalAmount);
    final inn = rows
        .where((e) => e.category.isIncome)
        .fold(0, (a, e) => a + e.totalAmount);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 13, 16, 3),
      child: Row(
        children: [
          Expanded(
            child: Text(
              name(day),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: s.onSurfaceVariant,
              ),
            ),
          ),
          if (inn > 0)
            Text(
              won(context, inn, sign: '+'),
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: incomeColor(context),
              ),
            ),
          if (inn > 0 && out > 0) const SizedBox(width: 8),
          if (out > 0)
            Text(
              won(context, out, sign: '-'),
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: s.outline,
              ),
            ),
        ],
      ),
    );
  }
}
