import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Long edge after compression (PLAN §9 q4: tune against real searches).
const maxLongEdge = 1280;
const jpegQuality = 85;

/// trace.moe rejects larger uploads with 413.
const maxUploadBytes = 25 * 1024 * 1024;

/// Shrinks an image for upload: long edge at most [maxLongEdge], JPEG at
/// [jpegQuality], camera rotation applied. Runs off the UI thread.
///
/// Bytes it can't decode are returned as they are; trace.moe decodes with
/// ffmpeg and may still manage.
Future<Uint8List> compressForSearch(Uint8List bytes) =>
    Isolate.run(() => _compress(bytes));

Uint8List _compress(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return bytes;
  final image = img.bakeOrientation(decoded);
  final longEdge = max(image.width, image.height);
  final resized = longEdge <= maxLongEdge
      ? image
      : image.width >= image.height
      ? img.copyResize(image, width: maxLongEdge)
      : img.copyResize(image, height: maxLongEdge);
  return img.encodeJpg(resized, quality: jpegQuality);
}
