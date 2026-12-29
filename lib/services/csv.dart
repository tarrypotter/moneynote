import 'package:intl/intl.dart';
import '../models/expense_model.dart';

/// 엑셀에서 바로 열리는 표. 글자 깨짐을 막으려고 맨 앞에 BOM을 둔다.
String expensesCsv(List<ExpenseModel> rows) {
  String q(String v) {
    // 엑셀이 수식으로 읽지 않게
    if (RegExp(r'^[=+\-@\t]').hasMatch(v)) v = "'$v";
    return RegExp(r'[",\n\r]').hasMatch(v) ? '"${v.replaceAll('"', '""')}"' : v;
  }

  final sorted = [...rows]..sort((a, b) => a.date.compareTo(b.date));
  return '\uFEFF날짜,구분,분류,이름,금액,결제수단,메모\r\n${[
    for (final e in sorted) [DateFormat('yyyy-MM-dd').format(e.date), e.category.isIncome ? '수입' : '지출', q(e.category.label), q(e.storeName), '${e.totalAmount}', q(e.paymentMethod), q(e.memo ?? '')].join(','),
  ].join('\r\n')}';
}
