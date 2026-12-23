import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'package:web/web.dart' as web;

/// 브라우저 저장소가 자동으로 비워지지 않도록 요청한다 (거절돼도 앱은 동작).
Future<void> requestPersistentStorage() async {
  try {
    await web.window.navigator.storage.persist().toDart;
  } catch (_) {}
}

void downloadJson(String fileName, Map<String, dynamic> data) {
  final text = const JsonEncoder.withIndent('  ').convert(data);
  final blob = web.Blob(
    [text.toJS].toJS,
    web.BlobPropertyBag(type: 'application/json'),
  );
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
