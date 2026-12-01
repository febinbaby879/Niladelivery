import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:web/web.dart' as web;
import '../utils/product_image_helper.dart';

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

Future<ProductImagePickResult?> pickProductImageFile() async {
  final list = await _pickProductImageFilesInternal(multiple: false);
  return list.isNotEmpty ? list.first : null;
}

Future<List<ProductImagePickResult>> pickProductImageFiles() =>
    _pickProductImageFilesInternal(multiple: true);

Future<List<ProductImagePickResult>> _pickProductImageFilesInternal({
  required bool multiple,
}) {
  final completer = Completer<List<ProductImagePickResult>>();
  final input = web.document.createElement('input') as web.HTMLInputElement
    ..type = 'file'
    ..accept = '.png,.webp,image/png,image/webp'
    ..multiple = multiple
    ..style.display = 'none';

  void cleanup() {
    input.remove();
  }

  input.onChange.first.then((_) async {
    try {
      final files = input.files;
      if (files == null || files.length == 0) {
        if (!completer.isCompleted) completer.complete(const []);
        return;
      }

      final results = <ProductImagePickResult>[];
      for (var i = 0; i < files.length; i++) {
        final file = files.item(i);
        if (file == null) continue;

        final arrayBuffer = await file.arrayBuffer().toDart;
        final rawBytes = arrayBuffer.toDart.asUint8List();
        final detectedMime = ProductImageHelper.detectAllowedMimeType(rawBytes);
        if (detectedMime == null) {
          throw FormatException(
            'File "${file.name}" is not a valid PNG or WebP image. Only PNG (.png) and WebP (.webp) are allowed.',
          );
        }

        Uint8List finalBytes = rawBytes;
        if (rawBytes.length > 260000) {
          finalBytes = await _compressProductImageOnWeb(
            file: file,
            preferredMime: detectedMime,
          );
        }

        results.add(
          ProductImageHelper.buildValidatedDataUrl(
            bytes: finalBytes,
            fileName: file.name,
          ),
        );
      }

      if (!completer.isCompleted) completer.complete(results);
    } catch (e) {
      if (!completer.isCompleted) completer.completeError(e);
    } finally {
      cleanup();
    }
  });

  input.addEventListener(
    'cancel',
    ((web.Event _) {
      if (!completer.isCompleted) completer.complete(const []);
      cleanup();
    }).toJS,
  );

  web.document.body?.appendChild(input);
  input.click();
  return completer.future;
}

Future<Uint8List> _compressProductImageOnWeb({
  required web.File file,
  required String preferredMime,
}) async {
  final objUrl = web.URL.createObjectURL(file);
  try {
    final img = web.HTMLImageElement()..src = objUrl;
    final loaded = Completer<void>();
    img.onLoad.first.then((_) {
      if (!loaded.isCompleted) loaded.complete();
    });
    img.onError.first.then((_) {
      if (!loaded.isCompleted) {
        loaded.completeError(
          const FormatException('Unable to read the selected PNG/WebP image.'),
        );
      }
    });
    await loaded.future;

    final origW = img.naturalWidth;
    final origH = img.naturalHeight;
    if (origW <= 0 || origH <= 0) {
      throw const FormatException('Invalid PNG/WebP image dimensions.');
    }

    const maxDim = 720.0;
    final scale = math.min(1.0, maxDim / math.max(origW, origH));
    final targetW = math.max(1, (origW * scale).round());
    final targetH = math.max(1, (origH * scale).round());

    final canvas = web.document.createElement('canvas') as web.HTMLCanvasElement
      ..width = targetW
      ..height = targetH;
    final ctx = canvas.getContext('2d') as web.CanvasRenderingContext2D?;
    if (ctx == null) {
      throw const FormatException('Canvas rendering unavailable.');
    }
    ctx.drawImage(img, 0, 0, targetW.toDouble(), targetH.toDouble());

    // Try WebP first when compressing large PNGs so size stays small with alpha.
    var dataUrl = canvas.toDataURL(preferredMime, 0.85.toJS);
    var decoded = _extractBytesIfValid(dataUrl);
    if (decoded == null || dataUrl.length > ProductImageHelper.maxDataUrlLength) {
      dataUrl = canvas.toDataURL('image/webp', 0.82.toJS);
      decoded = _extractBytesIfValid(dataUrl);
    }
    if (decoded == null) {
      throw const FormatException(
        'Could not process the selected image as PNG or WebP.',
      );
    }
    return decoded;
  } finally {
    web.URL.revokeObjectURL(objUrl);
  }
}

Uint8List? _extractBytesIfValid(String dataUrl) {
  final commaIdx = dataUrl.indexOf(',');
  if (commaIdx <= 0 || commaIdx + 1 >= dataUrl.length) return null;
  final bytes = base64Decode(dataUrl.substring(commaIdx + 1));
  if (ProductImageHelper.detectAllowedMimeType(bytes) == null) return null;
  return bytes;
}
