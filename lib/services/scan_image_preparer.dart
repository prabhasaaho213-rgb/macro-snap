import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Shared by upload normalization and the scan/result image cache keys.
const int scanImageMaxEdge = 1024;

/// Normalizes captured photos before upload to stay inside Vercel's request
/// body limit while retaining enough detail for food identification.
///
/// Call from a background isolate; decoding a full-resolution camera image can
/// otherwise block the scan screen's animation and input handling.
Uint8List prepareScanImageBytes(Uint8List sourceBytes) {
  final decoded = img.decodeImage(sourceBytes);
  if (decoded == null) {
    throw const FormatException('The captured photo could not be decoded.');
  }

  final oriented = img.bakeOrientation(decoded);
  final longestEdge = oriented.width >= oriented.height
      ? oriented.width
      : oriented.height;
  final resized = longestEdge > scanImageMaxEdge
      ? oriented.width >= oriented.height
            ? img.copyResize(oriented, width: scanImageMaxEdge)
            : img.copyResize(oriented, height: scanImageMaxEdge)
      : oriented;

  const maxUploadBytes = 4 * 1024 * 1024;
  for (final quality in const [82, 72, 62, 52]) {
    final jpeg = img.encodeJpg(resized, quality: quality);
    if (jpeg.length <= maxUploadBytes) return jpeg;
  }

  final compact = resized.width >= resized.height
      ? img.copyResize(resized, width: 768)
      : img.copyResize(resized, height: 768);
  final jpeg = img.encodeJpg(compact, quality: 52);
  if (jpeg.length > maxUploadBytes) {
    throw StateError('The photo could not be reduced below the upload limit.');
  }
  return jpeg;
}
