import 'package:sembast/sembast.dart';
import '../models/expense_model.dart';
import '../models/monthly_summary_model.dart';
import '../models/note_model.dart';

/// 로그인 없이 쓰므로 모든 기록의 주인은 이 기기 하나다.
const String kLocalUserId = 'local';

/// 기록을 이 기기(브라우저 IndexedDB)에만 저장한다. 서버로 보내는 데이터는 없다.
class LocalStore {
  LocalStore(this._db);

  static late LocalStore instance;

  static const String backupFormat = 'moneynote-backup';
  static const int backupVersion = 1;

  final Database _db;
  final _expenses = stringMapStoreFactory.store('expenses');
  final _notes = stringMapStoreFactory.store('notes');

  // ─── 지출·수입 ───

  Future<String> addExpense(ExpenseModel expense) =>
      _expenses.add(_db, expense.toMap());

  Future<void> updateExpense(ExpenseModel expense) =>
      _expenses.record(expense.id).put(_db, expense.toMap());

  Future<void> deleteExpense(ExpenseModel expense) =>
      _expenses.record(expense.id).delete(_db);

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

  Future<String> addNote(NoteModel note) => _notes.add(_db, note.toMap());

  Future<void> updateNote(NoteModel note) =>
      _notes.record(note.id).put(_db, note.toMap());

  Future<void> deleteNote(NoteModel note) => _notes.record(note.id).delete(_db);

  Stream<List<NoteModel>> getNotes() => _notes
      .query(finder: Finder(sortOrders: [SortOrder('updatedAt', false)]))
      .onSnapshots(_db)
      .map(
        (rows) => rows.map((r) => NoteModel.fromMap(r.key, r.value)).toList(),
      );

  // ─── JSON 백업 ───

  Future<Map<String, dynamic>> exportBackup() async {
    final expenses = await _expenses.find(_db);
    final notes = await _notes.find(_db);
    return {
      'format': backupFormat,
      'version': backupVersion,
      'exportedAt': DateTime.now().toIso8601String(),
      'expenses': [for (final r in expenses) {'id': r.key, ...r.value}],
      'notes': [for (final r in notes) {'id': r.key, ...r.value}],
    };
  }

  /// 파일 전체를 먼저 검사한 뒤 한 번에 쓴다. 잘못된 파일이면 기존 기록은 그대로다.
  static ({List<ExpenseModel> expenses, List<NoteModel> notes}) parseBackup(
    Object? data,
  ) {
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
      return (expenses: expenses, notes: notes);
    } catch (_) {
      throw const FormatException('백업 파일이 손상되어 읽을 수 없습니다.');
    }
  }

  Future<void> restore(
    ({List<ExpenseModel> expenses, List<NoteModel> notes}) backup, {
    required bool replace,
  }) => _db.transaction((txn) async {
    if (replace) {
      await _expenses.delete(txn);
      await _notes.delete(txn);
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
  });

  static String _monthKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}';
}
