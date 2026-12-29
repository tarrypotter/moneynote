/// 카드 승인 문자나 은행 알림에서 금액, 가게, 날짜를 읽는다. 기기 안에서만 처리한다.
class PaymentMessage {
  final int amount;
  final String name;
  final DateTime date;
  final bool income;
  final String? payment;
  const PaymentMessage(
    this.amount,
    this.name,
    this.date,
    this.income,
    this.payment,
  );
}

PaymentMessage? parseMessage(String text, {DateTime? now}) {
  final today = now ?? DateTime.now();
  final t = text.replaceAll('\r', '');
  final clean = t.replaceAll(
    RegExp(r'(누적|잔액|한도|포인트|적립)[^\d\n]{0,8}[\d,]+\s*원?'),
    ' ',
  );
  final m =
      RegExp(r'(\d{1,3}(?:,\d{3})+|\d{3,9})\s*원').firstMatch(clean) ??
      RegExp(r'(?:입금|출금|승인|결제|이체)\s*(\d{1,3}(?:,\d{3})+)').firstMatch(clean);
  if (m == null) return null;
  final amount = int.parse(m[1]!.replaceAll(',', ''));
  final cancel = RegExp(r'승인\s*취소|취소\s*승인|결제\s*취소').hasMatch(t);
  final income =
      cancel || (RegExp(r'입금|급여|환급|환불').hasMatch(t) && !t.contains('출금'));

  var date = today;
  final full = RegExp(
    r'(20\d\d)[.\-/년]\s*(\d{1,2})[.\-/월]\s*(\d{1,2})',
  ).firstMatch(t);
  final short = RegExp(
    r'(?:^|[^\d])(\d{1,2})[/.\-월]\s?(\d{1,2})일?(?=[^\d,]|$)',
  ).firstMatch(t);
  DateTime? make(int y, int mo, int d) {
    final v = DateTime(y, mo, d, 12);
    return v.month == mo && v.day == d ? v : null;
  }

  if (full != null) {
    date =
        make(int.parse(full[1]!), int.parse(full[2]!), int.parse(full[3]!)) ??
        date;
  } else if (short != null) {
    final mo = int.parse(short[1]!), d = int.parse(short[2]!);
    var v = make(today.year, mo, d);
    // 1월에 온 12월 문자처럼 앞날이 되면 작년 것이다
    if (v != null && v.difference(today).inDays > 7) {
      v = make(today.year - 1, mo, d);
    }
    date = v ?? date;
  }

  final pay = t.contains('카드')
      ? '카드'
      : RegExp(r'페이|토스').hasMatch(t)
      ? '간편결제'
      : RegExp(r'이체|출금|입금|송금').hasMatch(t)
      ? '계좌이체'
      : null;

  var c = t.replaceAll(RegExp(r'\[[^\]]*\]'), '\n');
  for (final r in [
    r'(누적|잔액|한도|포인트|적립)[^\n]*',
    r'\d{1,3}(?:,\d{3})+\s*원?|\d+\s*원',
    r'20\d\d[.\-/년]\s*\d{1,2}[.\-/월]\s*\d{1,2}일?',
    r'\d{1,2}[/.\-월]\s?\d{1,2}일?',
    r'\d{1,2}:\d{2}(:\d{2})?',
    r'\(?(일시불|\d+\s*개월)\)?',
    r'[가-힣A-Za-z]*(카드|은행|뱅크|페이)(\s*\([^)]*\))?',
    r'[가-힣]\*[가-힣]?\s*님?|[가-힣]{2,4}님',
    r'승인|취소|결제|사용|체크|신용|출금|입금|이체|금액|완료|안내|가맹점|내역|되었습니다|했습니다|합니다|Web발신|:',
    r'\([\d*]+\)',
  ]) {
    c = c.replaceAll(RegExp(r), '\n');
  }
  final names =
      c
          .split('\n')
          .map(
            (l) => l.replaceAll(RegExp(r'^[\s.,\-/|·()]+|[\s.,\-/|·()]+$'), ''),
          )
          .where((l) => l.length > 1 && RegExp('[가-힣A-Za-z]').hasMatch(l))
          .toList()
        ..sort((a, b) => b.length.compareTo(a.length));
  final name = names.isEmpty ? '' : names.first;
  return PaymentMessage(
    amount,
    cancel && name.isNotEmpty ? '$name 취소' : name,
    date,
    income,
    pay,
  );
}
