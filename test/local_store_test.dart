import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:pockee/models/category_model.dart';
import 'package:pockee/models/expense_model.dart';
import 'package:pockee/models/note_model.dart';
import 'package:pockee/services/local_store.dart';
import 'package:sembast/sembast_memory.dart';

ExpenseModel item(DateTime d, int won, ExpenseCategory c) => ExpenseModel(
  id: '',
  userId: kLocalUserId,
  storeName: '가게',
  date: d,
  totalAmount: won,
  items: [ExpenseItem(name: '물건', price: won)],
  category: c,
  paymentMethod: '카드',
  memo: '메모',
);
void main() {
  late LocalStore s;
  setUp(
    () async =>
        s = LocalStore(await newDatabaseFactoryMemory().openDatabase('t')),
  );
  final month = DateTime(2026, 12);

  test('월별 조회·합계·수정·삭제', () async {
    await s.addExpense(
      item(DateTime(2026, 12, 31, 23, 59), 1000, ExpenseCategory.food),
    );
    await s.addExpense(
      item(DateTime(2026, 12, 1), 5000, ExpenseCategory.salary),
    );
    await s.addExpense(item(DateTime(2027, 1, 1), 9999, ExpenseCategory.food));
    var list = await s.getExpenses(month).first;
    expect(list.map((e) => e.totalAmount), [1000, 5000]);
    var sum = LocalStore.summarize(month, list)!;
    expect(
      [sum.totalAmount, sum.totalIncome, sum.transactionCount],
      [1000, 5000, 2],
    );
    await s.updateExpense(list[0].copyWith(totalAmount: 2000));
    await s.deleteExpense(list[1]);
    list = await s.getExpenses(month).first;
    expect(list.single.totalAmount, 2000);
  });

  test('백업을 JSON으로 왕복하면 같은 기록', () async {
    final now = DateTime(2026, 12, 5, 10);
    await s.addExpense(item(now, 1200, ExpenseCategory.food));
    await s.addNote(
      NoteModel(
        id: '',
        userId: kLocalUserId,
        title: 'ㄱ',
        content: 'ㄴ',
        createdAt: now,
        updatedAt: now,
      ),
    );
    final text = json.encode(await s.exportBackup());
    final other = LocalStore(
      await newDatabaseFactoryMemory().openDatabase('o'),
    );
    await other.addExpense(item(now, 7, ExpenseCategory.food));
    final b = LocalStore.parseBackup(json.decode(text));
    await other.restore(b, replace: false);
    await other.restore(b, replace: false);
    expect((await other.getExpenses(month).first).length, 2);
    await other.restore(b, replace: true);
    final e = (await other.getExpenses(month).first).single;
    expect(
      [e.totalAmount, e.memo, e.items.single.name, e.date],
      [1200, '메모', '물건', now],
    );
    expect((await other.getNotes().first).single.content, 'ㄴ');
  });

  test('다른 파일이나 손상된 파일은 거절', () {
    for (final bad in [
      null,
      [],
      {'format': 'x'},
      {
        'format': 'moneynote-backup',
        'version': 1,
        'expenses': [
          {'id': 'a'},
        ],
        'notes': [],
      },
      {'format': 'moneynote-backup', 'version': 99},
    ]) {
      expect(() => LocalStore.parseBackup(bad), throwsFormatException);
    }
  });
}
