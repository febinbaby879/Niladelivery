import 'dart:async';
import 'dart:js_interop';
import 'package:web/web.dart' as web;

String? readLocalStorage(String key) => web.window.localStorage.getItem(key);

void writeLocalStorage(String key, String value) {
  web.window.localStorage.setItem(key, value);
}

void clearLocalStorage(String key) {
  web.window.localStorage.removeItem(key);
}

bool downloadTextFile(
  String filename,
  String content, {
  String mimeType = 'text/plain;charset=utf-8',
}) {
  final blob = web.Blob(
    <JSAny>[content.toJS].toJS,
    web.BlobPropertyBag(type: mimeType),
  );
  final url = web.URL.createObjectURL(blob);
  final anchor = web.document.createElement('a') as web.HTMLAnchorElement
    ..href = url
    ..download = filename
    ..style.display = 'none';
  web.document.body?.appendChild(anchor);
  anchor.click();
  anchor.remove();
  web.URL.revokeObjectURL(url);
  return true;
}

bool downloadJsonFile(String filename, String content) => downloadTextFile(
      filename,
      content,
      mimeType: 'application/json;charset=utf-8',
    );

Future<String?> pickJsonFile() {
  final completer = Completer<String?>();
  final input = web.document.createElement('input') as web.HTMLInputElement
    ..type = 'file'
    ..accept = '.json,application/json'
    ..style.display = 'none';

  void cleanup() {
    input.remove();
  }

  input.onChange.first.then((_) async {
    try {
      final files = input.files;
      if (files == null || files.length == 0) {
        if (!completer.isCompleted) completer.complete(null);
        return;
      }
      final file = files.item(0);
      if (file == null) {
        if (!completer.isCompleted) completer.complete(null);
        return;
      }
      final text = (await file.text().toDart).toDart;
      if (!completer.isCompleted) completer.complete(text);
    } catch (e) {
      if (!completer.isCompleted) completer.completeError(e);
    } finally {
      cleanup();
    }
  });

  input.addEventListener(
    'cancel',
    ((web.Event _) {
      if (!completer.isCompleted) completer.complete(null);
      cleanup();
    }).toJS,
  );

  web.document.body?.appendChild(input);
  input.click();
  return completer.future;
}
