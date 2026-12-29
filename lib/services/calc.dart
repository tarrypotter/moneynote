/// 금액 칸에 넣은 셈을 계산한다. '12,000+3,500×2'
int evalAmount(String text) {
  final t = text
      .replaceAll(RegExp(r'[,\s원]'), '')
      .replaceAll(RegExp(r'[xX*]'), '×')
      .replaceAll('/', '÷')
      .replaceAll('−', '-');
  final parts = RegExp(r'\d+|[+\-×÷]').allMatches(t).map((m) => m[0]!).toList();
  while (parts.isNotEmpty && int.tryParse(parts.last) == null) {
    parts.removeLast();
  }
  if (parts.isEmpty) return 0;
  final sums = <double>[];
  var op = '+';
  for (final p in parts) {
    final n = double.tryParse(p);
    if (n == null) {
      op = p;
      continue;
    }
    switch (op) {
      case '×':
        if (sums.isNotEmpty) sums.add(sums.removeLast() * n);
      case '÷':
        if (sums.isEmpty) break;
        final a = sums.removeLast();
        sums.add(n == 0 ? 0 : a / n);
      case '-':
        sums.add(-n);
      default:
        sums.add(n);
    }
  }
  return sums.fold<double>(0, (a, b) => a + b).round();
}
