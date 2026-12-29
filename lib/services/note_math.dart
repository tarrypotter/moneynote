/// 노트에 적힌 금액을 읽는다. '우유 3,000', '달걀 7900원', '고기 2만 5천원', '라면 1,200 x 3'
class NoteSum {
  final int count;
  final int total;
  final int checked; // ☑ 표시한 줄의 합
  final bool hasChecks;
  const NoteSum(this.count, this.total, this.checked, this.hasChecks);
}

const String kBoxOff = '☐ ';
const String kBoxOn = '☑ ';

final _man = RegExp(r'(\d+(?:\.\d+)?)\s*만\s*(?:(\d+)\s*천)?\s*(\d{3,4})?\s*원?');
final _chun = RegExp(r'(?<![\d.])(\d+)\s*천\s*원');
final _won = RegExp(r'(?<![\d.,\-/:])(\d{1,3}(?:,\d{3})+|\d+)\s*원');
final _bare = RegExp(
  r'(?<![\d.,\-/:])(\d{1,3}(?:,\d{3})+|\d{3,8})(?![\d.,\-/:]|\s*(?:월|일|년|시|분|개|g|kg|ml|L|%|호|동|층|번|쪽|명))',
);
final _times = RegExp(r'[xX×*]\s*(\d{1,3})(?!\d)');

int? lineAmount(String line) {
  final t = line.replaceAll(RegExp(r'\d{2,4}-\d{3,4}-\d{4}'), ' ');
  int? v;
  final m = _man.firstMatch(t);
  if (m != null) {
    v =
        (double.parse(m[1]!) * 10000).round() +
        (int.tryParse(m[2] ?? '') ?? 0) * 1000 +
        (int.tryParse(m[3] ?? '') ?? 0);
  } else {
    final c = _chun.firstMatch(t);
    final w = _won.allMatches(t);
    final b = _bare.allMatches(t);
    if (w.isNotEmpty) {
      v = int.parse(w.last[1]!.replaceAll(',', ''));
    } else if (c != null) {
      v = int.parse(c[1]!) * 1000;
    } else if (b.isNotEmpty) {
      v = int.parse(b.last[1]!.replaceAll(',', ''));
    }
  }
  if (v == null || v == 0) return null;
  final x = _times.firstMatch(t);
  final n = int.tryParse(x?[1] ?? '') ?? 1;
  return v * (n < 1 ? 1 : n);
}

NoteSum sumNote(String text) {
  var count = 0, total = 0, done = 0;
  var checks = false;
  for (final raw in text.split('\n')) {
    final line = raw.trimLeft();
    // '합계 12,000' 같은 줄까지 더하면 두 배가 된다
    if (RegExp(r'^(☐|☑)?\s*(합계|총|총액|총합)').hasMatch(line)) continue;
    final on = line.startsWith('☑');
    if (on || line.startsWith('☐')) checks = true;
    final v = lineAmount(line);
    if (v == null) continue;
    count++;
    total += v;
    if (on) done += v;
  }
  return NoteSum(count, total, done, checks);
}
