import 'dart:typed_data';
import 'dart:ui' as ui;

/// Publish pixels only, never camera EXIF such as GPS or device information.
/// A 1024px bound keeps even a full RGBA PNG under the 5 MiB bucket limit.
Future<Uint8List> listingPhotoPixels(Uint8List source) async {
  const maxSide = 1024;
  final buffer = await ui.ImmutableBuffer.fromUint8List(source);
  final codec = await ui.instantiateImageCodecWithSize(
    buffer,
    getTargetSize: (width, height) => ui.TargetImageSize(
      width: width > maxSide && width >= height ? maxSide : null,
      height: height > maxSide && height > width ? maxSide : null,
    ),
  );
  try {
    final frame = await codec.getNextFrame();
    try {
      final data = await frame.image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null)
        throw const FormatException('Не вдалося підготувати фото.');
      return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } finally {
      frame.image.dispose();
    }
  } finally {
    codec.dispose();
  }
}
