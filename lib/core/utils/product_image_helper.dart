import 'dart:convert';
import 'dart:typed_data';

class ProductImagePickResult {
  const ProductImagePickResult({
    required this.dataUrl,
    required this.fileName,
    required this.mimeType,
    required this.byteLength,
  });

  final String dataUrl;
  final String fileName;
  final String mimeType;
  final int byteLength;

  String get formatLabel => mimeType == 'image/webp' ? 'WEBP' : 'PNG';
}

/// Validates and encodes PNG / WebP product images for Firestore catalog items.
class ProductImageHelper {
  ProductImageHelper._();

  static const int maxDataUrlLength = 850000;
  static const int maxTotalImagesChars = 850000;

  static void validateImageArrayTotalSize(List<String> images) {
    final totalChars = images.fold<int>(0, (sum, s) => sum + s.length);
    if (totalChars > maxTotalImagesChars) {
      throw const FormatException(
        'Total combined size of images in this product exceeds Firestore limit. Please remove an image or upload smaller PNG/WebP files.',
      );
    }
  }

  static const List<int> _pngMagic = <int>[
    0x89,
    0x50,
    0x4E,
    0x47,
    0x0D,
    0x0A,
    0x1A,
    0x0A,
  ];

  /// Detects `'image/png'` or `'image/webp'` using binary file signatures.
  /// Returns `null` for any other format (e.g., JPEG, GIF, SVG).
  static String? detectAllowedMimeType(Uint8List bytes) {
    if (bytes.length >= _pngMagic.length) {
      var isPng = true;
      for (var i = 0; i < _pngMagic.length; i++) {
        if (bytes[i] != _pngMagic[i]) {
          isPng = false;
          break;
        }
      }
      if (isPng) return 'image/png';
    }

    if (bytes.length >= 12) {
      final isRiff = bytes[0] == 0x52 && // R
          bytes[1] == 0x49 && // I
          bytes[2] == 0x46 && // F
          bytes[3] == 0x46; // F
      final isWebp = bytes[8] == 0x57 && // W
          bytes[9] == 0x45 && // E
          bytes[10] == 0x42 && // B
          bytes[11] == 0x50; // P
      if (isRiff && isWebp) return 'image/webp';
    }

    return null;
  }

  static bool isAllowedExtension(String filename) {
    final lower = filename.trim().toLowerCase();
    return lower.endsWith('.png') || lower.endsWith('.webp');
  }

  /// Encodes validated PNG or WebP bytes into a data URI, throwing a
  /// descriptive [FormatException] if the format is not PNG/WebP or exceeds
  /// the Firestore storage limit.
  static ProductImagePickResult buildValidatedDataUrl({
    required Uint8List bytes,
    required String fileName,
  }) {
    final mime = detectAllowedMimeType(bytes);
    if (mime == null) {
      throw const FormatException(
        'Only PNG (.png) and WebP (.webp) images are allowed.',
      );
    }

    final dataUrl = 'data:$mime;base64,${base64Encode(bytes)}';
    if (dataUrl.length > maxDataUrlLength) {
      throw const FormatException(
        'Image is too large even after compression. Please use a smaller PNG or WebP image (under 600 KB).',
      );
    }

    return ProductImagePickResult(
      dataUrl: dataUrl,
      fileName: fileName,
      mimeType: mime,
      byteLength: bytes.length,
    );
  }

  static Uint8List? decodeDataUrl(String imageUrl) {
    final trimmed = imageUrl.trim();
    if (!trimmed.startsWith('data:image/')) return null;
    final commaIdx = trimmed.indexOf(',');
    if (commaIdx <= 0 || commaIdx + 1 >= trimmed.length) return null;
    try {
      return base64Decode(trimmed.substring(commaIdx + 1));
    } catch (_) {
      return null;
    }
  }

  static String? formatLabelFromUrl(String imageUrl) {
    final lower = imageUrl.trim().toLowerCase();
    if (lower.startsWith('data:image/webp') || lower.endsWith('.webp')) {
      return 'WEBP';
    }
    if (lower.startsWith('data:image/png') || lower.endsWith('.png')) {
      return 'PNG';
    }
    return null;
  }
}
