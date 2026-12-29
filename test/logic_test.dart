import 'package:flutter_test/flutter_test.dart';
import 'package:pockee/models/category_model.dart';
import 'package:pockee/models/recurring_model.dart';
import 'package:pockee/services/calc.dart';
import 'package:pockee/services/category_classifier_service.dart';
import 'package:pockee/services/local_store.dart';
import 'package:pockee/services/message_parser.dart';
import 'package:pockee/services/note_math.dart';
import 'package:sembast/sembast_memory.dart';

void main() {
  test('금액 셈', () {
    expect(evalAmount('12,000+3,500×2'), 19000);
    expect(evalAmount('30,000÷4'), 7500);
    expect(evalAmount('10,000-2,500+'), 7500);
    expect(evalAmount(''), 0);
    expect(evalAmount('100÷0'), 0);
  });

  test('노트에서 금액 읽기', () {
    int? v(String s) => lineAmount(s);
    expect(v('우유 3,000'), 3000);
    expect(v('달걀 7900원'), 7900);
    expect(v('고기 2만 5천원'), 25000);
    expect(v('고기 2만5000원'), 25000);
    expect(v('회비 3만'), 30000);
    expect(v('1.5만원'), 15000);
    expect(v('라면 1,200 x 3'), 3600);
    expect(v('사과 5개 1,000원'), 1000);
    expect(v('사과 1,000원 x5'), 5000);
    expect(v('커피 5천원'), 5000);
    expect(v('12월 25일 약속'), null);
    expect(v('2026-12-25'), null);
    expect(v('010-1234-5678'), null);
    expect(v('19:30 저녁'), null);
    expect(v('책 200쪽'), null);
    expect(v('물 500ml'), null);
    expect(v('할 일 3'), null);
    final s = sumNote('장보기\n☑ 우유 3,000\n☐ 달걀 7,900\n합계 10,900');
    expect([s.count, s.total, s.checked, s.hasChecks], [2, 10900, 3000, true]);
  });

  test('결제 문자', () {
    final now = DateTime(2026, 12, 29);
    final a = parseMessage(
      '[Web발신]\n신한카드(1234)승인 홍*동 12,500원(일시불)12/24 12:30 이디야커피 누적 320,000원',
      now: now,
    )!;
    expect(
      [a.amount, a.name, a.date.day, a.income, a.payment],
      [
        12500, '이디야커피', 24, false, '카드', //
      ],
    );
    final b = parseMessage(
      '[Web발신]\n12/25 09:00 110-***-123456\n입금 1,240,000\n잔액 2,000,000\n편의점알바',
      now: now,
    )!;
    expect(
      [b.amount, b.name, b.income, b.payment],
      [
        1240000, '편의점알바', true, '계좌이체', //
      ],
    );
    expect(parseMessage('안녕하세요'), null);
    final c = parseMessage(
      '국민카드 승인 5,000원 12/30 편의점',
      now: DateTime(2027, 1, 2),
    )!;
    expect(c.date, DateTime(2026, 12, 30, 12));
  });

  test('반복 내역 날짜', () {
    const r = RecurringModel(
      id: 'a',
      name: '월세',
      amount: 1,
      category: ExpenseCategory.housing, //
      paymentMethod: '카드',
      day: 31,
      last: '2026-10',
    );
    expect(r.dueDates(DateTime(2026, 12, 29)), [DateTime(2026, 11, 30)]);
    expect(r.dueDates(DateTime(2026, 12, 31, 9)).length, 2);
    expect(
      r.copyWith(last: '2027-01').next(DateTime(2027, 1, 31)),
      DateTime(2027, 2, 28),
    );
    expect(r.copyWith(active: false).dueDates(DateTime(2027, 12, 1)), isEmpty);
    final now = DateTime(2026, 12, 29);
    expect(RecurringModel.startAfter(5, now), '2026-12');
    expect(RecurringModel.startAfter(29, now), '2026-11');
    expect(RecurringModel.startAfter(29, now, written: now), '2026-12');
    expect(RecurringModel.startAfter(30, now), '2026-11');
    expect(
      RecurringModel.startAfter(5, now, written: DateTime(2026, 9, 5)),
      '2026-12',
    );
  });

  test('예전 분류 이름은 그대로 읽힌다', () {
    for (final n in [
      '식비',
      '교통',
      '쇼핑',
      '의료',
      '문화',
      '주거',
      '교육',
      '기타지출',
      '급여',
      '용돈',
      '기타수입',
    ]) {
      expect(ExpenseCategory.fromString(n).label, n);
    }
    expect(ExpenseCategory.fromString('기타'), ExpenseCategory.other);
    expect(
      CategoryClassifierService.classifyLocally(storeName: '스타벅스 둔산'),
      ExpenseCategory.cafe,
    );
    expect(
      CategoryClassifierService.classifyLocally(storeName: '카카오T 택시'),
      ExpenseCategory.transport,
    );
  });

  test('반복 내역과 예산도 백업에 들어가고, 2.x 백업도 읽는다', () async {
    final s = LocalStore(await newDatabaseFactoryMemory().openDatabase('a'));
    await s.saveBudget({
      'total': 5,
      'categories': {'식비': 3},
    });
    await s.saveRecurring(
      const RecurringModel(
        id: '',
        name: '월세',
        amount: 9,
        category: ExpenseCategory.housing, //
        paymentMethod: '카드',
        day: 5,
        last: '2026-11',
      ),
    );
    final b = LocalStore.parseBackup(await s.exportBackup());
    final o = LocalStore(await newDatabaseFactoryMemory().openDatabase('b'));
    await o.restore(b, replace: false);
    expect((await o.getBudget())['total'], 5);
    expect((await o.getRecurring()).single.name, '월세');
    final old = LocalStore.parseBackup({
      'format': 'moneynote-backup',
      'version': 1,
      'expenses': [],
      'notes': [], //
    });
    await o.restore(old, replace: true);
    expect(await o.getRecurring(), isEmpty);
    expect(await o.getBudget(), isEmpty);
  });
}
