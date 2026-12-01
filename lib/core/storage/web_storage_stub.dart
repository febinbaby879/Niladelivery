import '../utils/product_image_helper.dart';

final Map<String, String> _memoryStorage = <String, String>{};

String? readLocalStorage(String key) => _memoryStorage[key];

void writeLocalStorage(String key, String value) {
  _memoryStorage[key] = value;
}

void clearLocalStorage(String key) {
  _memoryStorage.remove(key);
}

bool downloadTextFile(
  String filename,
  String content, {
  String mimeType = 'text/plain;charset=utf-8',
}) =>
    false;

bool downloadJsonFile(String filename, String content) => downloadTextFile(
      filename,
      content,
      mimeType: 'application/json;charset=utf-8',
    );

Future<String?> pickJsonFile() async => null;

Future<ProductImagePickResult?> pickProductImageFile() async => null;

Future<List<ProductImagePickResult>> pickProductImageFiles() async => const [];
