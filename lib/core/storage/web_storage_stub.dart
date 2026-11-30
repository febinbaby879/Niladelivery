final Map<String, String> _memoryStorage = <String, String>{};

String? readLocalStorage(String key) => _memoryStorage[key];

void writeLocalStorage(String key, String value) {
  _memoryStorage[key] = value;
}

void clearLocalStorage(String key) {
  _memoryStorage.remove(key);
}

bool downloadJsonFile(String filename, String content) => false;

Future<String?> pickJsonFile() async => null;
