import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kore/data/tracemoe/compress.dart';

Uint8List png(int width, int height) =>
    img.encodePng(img.Image(width: width, height: height));

Future<(int, int)> sizeAfter(Uint8List bytes) async {
  final out = img.decodeImage(await compressForSearch(bytes))!;
  return (out.width, out.height);
}

void main() {
  test(
    'a large landscape image is scaled to 1280 px on the long edge',
    () async {
      expect(await sizeAfter(png(2560, 1440)), (1280, 720));
    },
  );

  test('a tall screenshot is scaled by its height', () async {
    expect(await sizeAfter(png(1080, 2400)), (576, 1280));
  });

  test('a small image keeps its size', () async {
    expect(await sizeAfter(png(640, 360)), (640, 360));
  });

  test('the output is JPEG', () async {
    final out = await compressForSearch(png(10, 10));
    expect(img.findDecoderForData(out), isA<img.JpegDecoder>());
  });

  test(
    'bytes it cannot decode are passed through for trace.moe to try',
    () async {
      final junk = Uint8List.fromList([1, 2, 3, 4]);
      expect(await compressForSearch(junk), junk);
    },
  );
}
