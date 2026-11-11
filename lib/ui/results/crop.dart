import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_cropper/image_cropper.dart';

/// Opens the native crop screen on [image]; null when the user cancels.
typedef CropImage = Future<File?> Function(File image);

final cropImageProvider = Provider<CropImage>(
  (ref) => (image) async {
    final cropped = await ImageCropper().cropImage(
      sourcePath: image.path,
      // Searched again right away and compressed then; keep detail here.
      compressQuality: 95,
      uiSettings: [
        AndroidUiSettings(
          toolbarTitle: 'Crop to the anime frame',
          initAspectRatio: CropAspectRatioPreset.original,
          lockAspectRatio: false,
        ),
      ],
    );
    return cropped == null ? null : File(cropped.path);
  },
);
