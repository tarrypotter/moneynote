import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../providers/book_provider.dart';
import '../providers/expense_provider.dart';
import '../providers/theme_provider.dart';
import '../services/backup_file.dart';
import '../services/csv.dart';
import '../services/local_store.dart';
import '../services/receipt_ocr_service.dart';
import '../widgets/ui.dart';
import 'budget_screen.dart';
import 'recurring_screen.dart';

const kAppVersion = '3.0.0';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  void _toast(String text, {bool error = false, VoidCallback? undo}) {
    if (mounted) showToast(context, text, error: error, undo: undo);
  }

  Future<void> _import() async {
    final book = context.read<BookProvider>();
    final text = await pickJsonText();
    if (text == null || !mounted) return;
    try {
      final Object? decoded;
      try {
        decoded = json.decode(text);
      } on FormatException {
        throw const FormatException('백업 파일이 아니에요');
      }
      final backup = LocalStore.parseBackup(decoded);
      final replace = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('백업 불러오기'),
          content: Text(
            '내역 ${backup.expenses.length}건, 노트 ${backup.notes.length}개가 들어 있어요. '
            '지금 기록에 더할까요, 지금 기록을 지우고 바꿀까요?',
            style: const TextStyle(height: 1.5),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('취소'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('바꾸기'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('더하기'),
            ),
          ],
        ),
      );
      if (replace == null) return;
      // 되돌릴 수 있게 지금 기록을 담아 둔다
      final before = LocalStore.parseBackup(
        json.decode(json.encode(await LocalStore.instance.exportBackup())),
      );
      await LocalStore.instance.restore(backup, replace: replace);
      await book.load();
      _toast(
        '백업을 불러왔어요',
        undo: () async {
          await LocalStore.instance.restore(before, replace: true);
          await book.load();
        },
      );
    } on FormatException catch (e) {
      _toast(e.message, error: true);
    } catch (e) {
      _toast('불러오지 못했어요: $e', error: true);
    }
  }

  void _csv() {
    final rows = context.read<ExpenseProvider>().all;
    if (rows.isEmpty) return _toast('내역이 없어요');
    downloadText(
      'moneynote-${DateFormat('yyyyMMdd').format(DateTime.now())}.csv',
      expensesCsv(rows),
      'text/csv;charset=utf-8',
    );
    _toast('내역 ${rows.length}건을 파일로 받았어요');
  }

  Future<void> _editKey() async {
    final controller = TextEditingController();
    final key = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('사진 읽기 키'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Google AI Studio에서 받은 Gemini API 키를 넣어 주세요. '
              '키는 이 기기에만 저장되고 백업에는 들어가지 않아요. '
              '읽을 사진은 Google로 보내져요.',
              style: TextStyle(fontSize: 14, height: 1.5),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: controller,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Gemini API 키'),
            ),
          ],
        ),
        actions: [
          if (ReceiptOcrService.isConfigured)
            TextButton(
              onPressed: () => Navigator.pop(context, ''),
              child: const Text('키 지우기'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: () {
              final v = controller.text.trim();
              if (v.isNotEmpty) Navigator.pop(context, v);
            },
            child: const Text('저장'),
          ),
        ],
      ),
    );
    if (key == null) return;
    await ReceiptOcrService.saveApiKey(key);
    if (mounted) setState(() {});
    _toast(key.isEmpty ? '키를 지웠어요' : '키를 저장했어요');
  }

  void _install() => showDialog<void>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('홈 화면에 추가'),
      content: Text(
        Theme.of(c).platform == TargetPlatform.iOS
            ? '사파리의 공유 버튼을 누르고 홈 화면에 추가를 고르세요.'
            : '브라우저 메뉴에서 앱 설치나 홈 화면에 추가를 고르세요.',
        style: const TextStyle(height: 1.5),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(c),
          child: const Text('확인'),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeProvider>();
    final book = context.watch<BookProvider>();
    final s = Theme.of(context).colorScheme;
    Widget tile(
      IconData i,
      String t,
      VoidCallback tap, {
      String? sub,
      String? value,
    }) => ListTile(
      leading: Icon(i, size: 22),
      title: Text(t),
      subtitle: sub == null ? null : Text(sub),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (value != null)
            Text(
              value,
              style: TextStyle(fontSize: 14, color: s.onSurfaceVariant),
            ),
          Icon(Icons.chevron_right_rounded, size: 20, color: s.outline),
        ],
      ),
      onTap: tap,
    );
    Widget group(List<Widget> c) => Panel(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (final (i, w) in c.indexed) ...[
            if (i > 0) const Divider(indent: 16, endIndent: 16),
            w,
          ],
        ],
      ),
    );
    final last = book.lastBackup;
    return Scaffold(
      appBar: AppBar(title: const Text('설정')),
      body: SafeArea(
        child: CenterBox(
          max: 620,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              const SectionTitle('화면'),
              SegmentedButton<ThemeMode>(
                showSelectedIcon: false,
                style: const ButtonStyle(
                  minimumSize: WidgetStatePropertyAll(Size.fromHeight(46)),
                ),
                segments: const [
                  ButtonSegment(value: ThemeMode.system, label: Text('자동')),
                  ButtonSegment(value: ThemeMode.light, label: Text('밝게')),
                  ButtonSegment(value: ThemeMode.dark, label: Text('어둡게')),
                ],
                selected: {theme.themeMode},
                onSelectionChanged: (v) => theme.setMode(v.first),
              ),
              const SectionTitle('가계부'),
              group([
                tile(
                  Icons.speed_rounded,
                  '한 달 예산',
                  () => pushPage(context, const BudgetScreen()),
                  value: book.budget == 0 ? null : won(context, book.budget),
                ),
                tile(
                  Icons.event_repeat_rounded,
                  '반복 내역',
                  () => pushPage(context, const RecurringScreen()),
                  value: book.recurring.isEmpty
                      ? null
                      : '${book.recurring.length}개',
                ),
                tile(
                  Icons.document_scanner_outlined,
                  '사진 읽기 키',
                  _editKey,
                  value: ReceiptOcrService.isConfigured ? '저장됨' : null,
                ),
              ]),
              const SectionTitle('기록'),
              group([
                tile(
                  Icons.download_rounded,
                  '백업 파일 받기',
                  () => exportBackupFile(context),
                  sub: last == null
                      ? '이 기기에만 저장되니 가끔 받아 두세요'
                      : '마지막 백업 ${DateFormat('yyyy.M.d').format(last)}',
                ),
                tile(Icons.upload_file_rounded, '백업 불러오기', _import),
                tile(Icons.table_view_outlined, '엑셀용 파일 받기', _csv),
              ]),
              if (!isInstalledApp) ...[
                const SectionTitle('앱'),
                group([
                  tile(Icons.add_to_home_screen_rounded, '홈 화면에 추가', _install),
                ]),
              ],
              const SizedBox(height: 28),
              Center(
                child: Text(
                  'MoneyNote $kAppVersion',
                  style: TextStyle(fontSize: 12.5, color: s.outline),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
