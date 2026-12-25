import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../providers/theme_provider.dart';
import '../services/backup_file.dart';
import '../services/local_store.dart';
import '../services/receipt_ocr_service.dart';
import '../widgets/ui.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  void _toast(String text) {
    if (!mounted) return;
    showToast(context, text);
  }

  Future<void> _export() async {
    try {
      final data = await LocalStore.instance.exportBackup();
      final stamp = DateFormat('yyyyMMdd-HHmm').format(DateTime.now());
      downloadJson('moneynote-backup-$stamp.json', data);
      _toast(
        '내역 ${(data['expenses'] as List).length}건, 노트 ${(data['notes'] as List).length}개를 백업했어요',
      );
    } catch (e) {
      _toast('백업하지 못했어요: $e');
    }
  }

  Future<void> _import() async {
    final text = await pickJsonText();
    if (text == null || !mounted) return;
    try {
      final Object? decoded;
      try {
        decoded = json.decode(text);
      } on FormatException {
        throw const FormatException('JSON 파일이 아닙니다.');
      }
      final backup = LocalStore.parseBackup(decoded);
      final replace = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('백업 불러오기'),
          content: Text(
            '내역 ${backup.expenses.length}건, 노트 ${backup.notes.length}개가 들어 있어요.\n\n'
            '합치기는 지금 기록을 남겨 두고, 덮어쓰기는 지금 기록을 모두 지운 뒤 불러옵니다.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('취소'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('덮어쓰기'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('합치기'),
            ),
          ],
        ),
      );
      if (replace == null) return;
      await LocalStore.instance.restore(backup, replace: replace);
      _toast('백업을 불러왔어요');
    } on FormatException catch (e) {
      _toast(e.message);
    } catch (e) {
      _toast('불러오지 못했어요: $e');
    }
  }

  Future<void> _editKey() async {
    final controller = TextEditingController();
    final key = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('AI 스캔 키'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Google AI Studio에서 받은 Gemini API 키를 넣어주세요. '
              '키는 이 기기에만 저장되고 백업 파일에는 들어가지 않아요. '
              '스캔할 때 사진은 분석을 위해 Google로 전송됩니다.',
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final themeProvider = context.watch<ThemeProvider>();

    Widget heading(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
      child: Text(
        text,
        style: theme.textTheme.labelLarge?.copyWith(
          color: scheme.primary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
    Widget group(List<Widget> children) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Material(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: Column(children: children),
      ),
    );

    return LayoutBuilder(
      builder: (context, box) => Scaffold(
        appBar: AppBar(
          titleSpacing: sideSpace(box.maxWidth) + 20,
          title: const Text(
            '설정',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        body: ListView(
          padding: sideGap(box.maxWidth),
          children: [
            const SizedBox(height: 8),
            group([
              ListTile(
                contentPadding: const EdgeInsets.all(16),
                leading: CircleAvatar(
                  radius: 24,
                  backgroundColor: scheme.primary,
                  child: Icon(
                    Icons.phone_iphone_rounded,
                    color: scheme.onPrimary,
                  ),
                ),
                title: const Text(
                  '이 기기에만 저장돼요',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: const Text(
                  '로그인 없이 씁니다. 브라우저 데이터를 지우면 사라지니 가끔 백업해 주세요.',
                ),
              ),
            ]),
            heading('백업'),
            group([
              ListTile(
                onTap: _export,
                leading: const Icon(Icons.download_rounded),
                title: const Text('JSON으로 백업하기'),
                subtitle: const Text('내역·노트·영수증 사진을 파일 하나로'),
              ),
              const Divider(height: 1),
              ListTile(
                onTap: _import,
                leading: const Icon(Icons.upload_file_rounded),
                title: const Text('백업 불러오기'),
                subtitle: const Text('합치기 또는 덮어쓰기'),
              ),
            ]),
            heading('앱 설정'),
            group([
              SwitchListTile(
                value: theme.brightness == Brightness.dark,
                onChanged: themeProvider.toggleTheme,
                title: const Text('어두운 화면'),
                secondary: Icon(
                  theme.brightness == Brightness.dark
                      ? Icons.dark_mode_rounded
                      : Icons.light_mode_rounded,
                ),
              ),
              const Divider(height: 1),
              ListTile(
                onTap: _editKey,
                leading: const Icon(Icons.auto_awesome_rounded),
                title: const Text('AI 스캔 키'),
                subtitle: Text(
                  ReceiptOcrService.isConfigured ? '저장됨' : '영수증·뱅킹 스캔에 필요해요',
                ),
                trailing: const Icon(Icons.chevron_right_rounded, size: 20),
              ),
            ]),
            const SizedBox(height: 40),
            Center(
              child: Text(
                'MoneyNote v2.1.0',
                style: TextStyle(fontSize: 12, color: scheme.outline),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
