import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:web/web.dart' as web;
import '../providers/book_provider.dart';
import '../widgets/ui.dart';
import 'local_store.dart';

/// 브라우저 저장소가 자동으로 비워지지 않도록 요청한다 (거절돼도 앱은 동작).
Future<void> requestPersistentStorage() async {
  try {
    await web.window.navigator.storage.persist().toDart;
  } catch (_) {}
}

void downloadJson(String fileName, Map<String, dynamic> data) => downloadText(
  fileName,
  const JsonEncoder.withIndent('  ').convert(data),
  'application/json',
);

void downloadText(String fileName, String text, String type) {
  final blob = web.Blob([text.toJS].toJS, web.BlobPropertyBag(type: type));
  final url = web.URL.createObjectURL(blob);
  final a = web.HTMLAnchorElement()
    ..href = url
    ..download = fileName;
  web.document.body!.append(a);
  a.click();
  a.remove();
  Timer(const Duration(seconds: 30), () => web.URL.revokeObjectURL(url));
}

/// 파일을 고르면 내용을, 취소하면 null을 돌려준다.
Future<String?> pickJsonText() {
  final done = Completer<String?>();
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = '.json,application/json'
    ..id = 'moneynote-backup-input';
  input.style.display = 'none';
  void finish(String? v) {
    input.remove();
    if (!done.isCompleted) done.complete(v);
  }

  input.addEventListener(
    'change',
    ((web.Event _) {
      final file = input.files?.item(0);
      if (file == null) return finish(null);
      file.text().toDart.then(
        (t) => finish(t.toDart),
        onError: (_) => finish(''),
      );
    }).toJS,
  );
  input.addEventListener('cancel', ((web.Event _) => finish(null)).toJS);
  web.document.body!.append(input);
  input.click();
  return done.future;
}

/// 백업 파일을 받고 날짜를 남긴다.
Future<void> exportBackupFile(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  final book = context.read<BookProvider>();
  try {
    final data = await LocalStore.instance.exportBackup();
    final stamp = DateFormat('yyyyMMdd-HHmm').format(DateTime.now());
    downloadJson('moneynote-backup-$stamp.json', data);
    await book.markBackup();
    toastOn(
      messenger,
      '내역 ${(data['expenses'] as List).length}건, 노트 ${(data['notes'] as List).length}개를 백업했어요',
    );
  } catch (e) {
    toastOn(messenger, '백업하지 못했어요: $e', error: true);
  }
}

/// 홈 화면 아이콘을 길게 눌러 고른 바로가기. 한 번 읽고 주소에서 지운다.
String? takeShortcut() {
  final url = Uri.base;
  final go = url.queryParameters['go'];
  if (go == null) return null;
  try {
    web.window.history.replaceState(
      web.window.history.state,
      '',
      web.window.location.pathname + web.window.location.hash,
    );
  } catch (_) {}
  return go;
}

bool get isInstalledApp =>
    web.window.matchMedia('(display-mode: standalone)').matches;
