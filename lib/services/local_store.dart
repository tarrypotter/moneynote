import 'package:sembast/sembast.dart';
import '../models/expense_model.dart';
import '../models/monthly_summary_model.dart';
import '../models/note_model.dart';
import '../models/recurring_model.dart';

/// 로그인 없이 쓰므로 모든 기록의 주인은 이 기기 하나다.
const String kLocalUserId = 'local';

typedef BackupData = ({
  List<ExpenseModel> expenses,
  List<NoteModel> notes,
  List<RecurringModel> recurring,
  Map<String, dynamic>? budget,
});

/// 기록을 이 기기(브라우저 IndexedDB)에만 저장한다. 서버로 보내는 데이터는 없다.
class LocalStore {
  LocalStore(this._db);

  static late LocalStore instance;

  static const String backupFormat = 'moneynote-backup';
  static const int backupVersion = 1;

  final Database _db;
  final _expenses = stringMapStoreFactory.store('expenses');
  final _notes = stringMapStoreFactory.store('notes');
  final _recurring = stringMapStoreFactory.store('recurring');
  final _meta = stringMapStoreFactory.store('meta');

  // ─── 지출·수입 ───

  /// 이름(id)이 정해진 기록은 그 이름으로 넣는다 (되살리기, 반복 내역).
  Future<String> addExpense(ExpenseModel expense) async {
    if (expense.id.isEmpty) return _expenses.add(_db, expense.toMap());
    await _expenses.record(expense.id).put(_db, expense.toMap());
    return expense.id;
  }

  Future<void> updateExpense(ExpenseModel expense) =>
      _expenses.record(expense.id).put(_db, expense.toMap());

  Future<void> deleteExpense(ExpenseModel expense) =>
      _expenses.record(expense.id).delete(_db);

  /// 모든 기록. 최근 것부터.
  Stream<List<ExpenseModel>> getAllExpenses() => _expenses
      .query(finder: Finder(sortOrders: [SortOrder('date', false)]))
      .onSnapshots(_db)
      .map(
        (rows) =>
            rows.map((r) => ExpenseModel.fromMap(r.key, r.value)).toList(),
      );

  Stream<List<ExpenseModel>> getExpenses(DateTime month) {
    final prefix = _monthKey(month);
    return _expenses
        .query(
          finder: Finder(
            filter: Filter.custom(
              (r) => (r['date'] as String? ?? '').startsWith(prefix),
            ),
            sortOrders: [SortOrder('date', false)],
          ),
        )
        .onSnapshots(_db)
        .map(
          (rows) =>
              rows.map((r) => ExpenseModel.fromMap(r.key, r.value)).toList(),
        );
  }

  /// 월간 요약은 따로 저장하지 않고 그 달 기록에서 계산한다.
  static MonthlySummaryModel? summarize(
    DateTime month,
    List<ExpenseModel> expenses,
  ) {
    if (expenses.isEmpty) return null;
    var spent = 0;
    var income = 0;
    final totals = <String, int>{};
    for (final e in expenses) {
      if (e.category.isIncome) {
        income += e.totalAmount;
      } else {
        spent += e.totalAmount;
      }
      totals.update(
        e.category.label,
        (v) => v + e.totalAmount,
        ifAbsent: () => e.totalAmount,
      );
    }
    return MonthlySummaryModel(
      id: _monthKey(month),
      userId: kLocalUserId,
      totalAmount: spent,
      totalIncome: income,
      categoryTotals: totals,
      transactionCount: expenses.length,
    );
  }

  // ─── 노트 ───

  Future<String> addNote(NoteModel note) async {
    if (note.id.isEmpty) return _notes.add(_db, note.toMap());
    await _notes.record(note.id).put(_db, note.toMap());
    return note.id;
  }

  Future<void> updateNote(NoteModel note) =>
      _notes.record(note.id).put(_db, note.toMap());

  Future<void> deleteNote(NoteModel note) => _notes.record(note.id).delete(_db);

  Stream<List<NoteModel>> getNotes() => _notes
      .query(finder: Finder(sortOrders: [SortOrder('updatedAt', false)]))
      .onSnapshots(_db)
      .map(
        (rows) => rows.map((r) => NoteModel.fromMap(r.key, r.value)).toList(),
      );

  // ─── 반복 내역과 예산 ───

  Future<List<RecurringModel>> getRecurring() async => [
    for (final r in await _recurring.find(_db))
      RecurringModel.fromMap(r.key, r.value),
  ];

  Future<String> saveRecurring(RecurringModel r) async {
    if (r.id.isEmpty) return _recurring.add(_db, r.toMap());
    await _recurring.record(r.id).put(_db, r.toMap());
    return r.id;
  }

  Future<void> deleteRecurring(RecurringModel r) =>
      _recurring.record(r.id).delete(_db);

  Future<Map<String, dynamic>> getBudget() async =>
      Map<String, dynamic>.from(await _meta.record('budget').get(_db) ?? {});

  Future<void> saveBudget(Map<String, dynamic> budget) =>
      _meta.record('budget').put(_db, budget);

  // ─── JSON 백업 ───

  Future<Map<String, dynamic>> exportBackup() async {
    final expenses = await _expenses.find(_db);
    final notes = await _notes.find(_db);
    final recurring = await _recurring.find(_db);
    return {
      'format': backupFormat,
      'version': backupVersion,
      'exportedAt': DateTime.now().toIso8601String(),
      'expenses': [
        for (final r in expenses) {'id': r.key, ...r.value},
      ],
      'notes': [
        for (final r in notes) {'id': r.key, ...r.value},
      ],
      'recurring': [
        for (final r in recurring) {'id': r.key, ...r.value},
      ],
      'budget': await getBudget(),
    };
  }

  /// 파일 전체를 먼저 검사한 뒤 한 번에 쓴다. 잘못된 파일이면 기존 기록은 그대로다.
  static BackupData parseBackup(Object? data) {
    if (data is! Map || data['format'] != backupFormat) {
      throw const FormatException('MoneyNote 백업 파일이 아닙니다.');
    }
    if (data['version'] is! int || (data['version'] as int) > backupVersion) {
      throw const FormatException('더 새로운 버전에서 만든 백업 파일입니다.');
    }
    try {
      String idOf(Map<String, dynamic> m) {
        final id = m['id'] as String;
        if (id.isEmpty) throw const FormatException('id');
        return id;
      }

      final expenses = [
        for (final row in data['expenses'] as List)
          () {
            final m = Map<String, dynamic>.from(row as Map);
            return ExpenseModel.fromMap(idOf(m), m);
          }(),
      ];
      final notes = [
        for (final row in data['notes'] as List)
          () {
            final m = Map<String, dynamic>.from(row as Map);
            return NoteModel.fromMap(idOf(m), m);
          }(),
      ];
      // 2.x에서 만든 백업에는 아래 두 가지가 없다.
      final recurring = [
        for (final row in (data['recurring'] as List? ?? const []))
          () {
            final m = Map<String, dynamic>.from(row as Map);
            return RecurringModel.fromMap(idOf(m), m);
          }(),
      ];
      final b = data['budget'];
      return (
        expenses: expenses,
        notes: notes,
        recurring: recurring,
        budget: b is Map ? Map<String, dynamic>.from(b) : null,
      );
    } catch (_) {
      throw const FormatException('백업 파일이 손상되어 읽을 수 없습니다.');
    }
  }

  Future<void> restore(BackupData backup, {required bool replace}) =>
      _db.transaction((txn) async {
        if (replace) {
          await _expenses.delete(txn);
          await _notes.delete(txn);
          await _recurring.delete(txn);
          await _meta.record('budget').delete(txn);
        }
        for (final e in backup.expenses) {
          await _expenses.record(e.id).put(txn, e.toMap());
        }
        for (final n in backup.notes) {
          // 병합할 때 이 기기 노트가 더 최신이면 덮어쓰지 않는다.
          final current = await _notes.record(n.id).get(txn);
          if (current != null &&
              NoteModel.fromMap(n.id, current).updatedAt.isAfter(n.updatedAt)) {
            continue;
          }
          await _notes.record(n.id).put(txn, n.toMap());
        }
        for (final r in backup.recurring) {
          // 합칠 때 이 기기에서 이미 적은 달을 되돌리지 않는다.
          final cur = await _recurring.record(r.id).get(txn);
          final last = cur == null ? '' : '${cur['last'] ?? ''}';
          await _recurring
              .record(r.id)
              .put(
                txn,
                (last.compareTo(r.last) > 0 ? r.copyWith(last: last) : r)
                    .toMap(),
              );
        }
        final budget = backup.budget;
        if (budget != null &&
            budget.isNotEmpty &&
            (replace || await _meta.record('budget').get(txn) == null)) {
          await _meta.record('budget').put(txn, budget);
        }
      });

  static String _monthKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}';
}
