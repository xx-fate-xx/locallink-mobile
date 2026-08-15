import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:image_picker/image_picker.dart';

import '../widgets/image_picker_widget.dart';

/// Result returned by [pickAndFilterImages].
class ImagePickResult {
  final List<XFile> toAdd;
  final String caption;
  final bool showLimitNotice;
  final bool hasUnsupportedFormat;
  final bool hasOversizedImages;

  const ImagePickResult({
    required this.toAdd,
    required this.caption,
    required this.showLimitNotice,
    this.hasUnsupportedFormat = false,
    this.hasOversizedImages = false,
  });
}

/// Opens the image picker, deduplicates against [alreadySelected], and
/// enforces the [remainingSlots] limit.
///
/// Optional [allowedExtensions] and [maxFileSizeBytes] enable per-feature
/// validation (e.g. services feature).
///
/// Returns an [ImagePickResult] with an empty [ImagePickResult.toAdd] list
/// when the user cancelled or no valid images were selected.
Future<ImagePickResult> pickAndFilterImages({
  required BuildContext context,
  required ImagePicker picker,
  required int remainingSlots,
  int? totalLimit,
  required int imageQuality,
  required double maxDimension,
  required List<XFile> alreadySelected,
  bool requestFullMetadata = true,
  String initialCaption = '',
  List<String>? allowedExtensions,
  int? maxFileSizeBytes,
}) async {
  if (remainingSlots <= 0) {
    return ImagePickResult(
      toAdd: const [],
      caption: initialCaption,
      showLimitNotice: false,
    );
  }

  final pickedResult = await AppImagePicker.pickImagesWithCaption(
    context,
    picker: picker,
    remainingSlots: remainingSlots,
    totalLimit: totalLimit ?? remainingSlots,
    imageQuality: imageQuality,
    maxWidth: maxDimension,
    maxHeight: maxDimension,
    requestFullMetadata: requestFullMetadata,
    initialCaption: initialCaption,
  );

  if (pickedResult.files.isEmpty) {
    return ImagePickResult(
      toAdd: const [],
      caption: pickedResult.caption,
      showLimitNotice: false,
    );
  }

  var showLimitNotice = false;
  var hasUnsupportedFormat = false;
  var hasOversizedImages = false;
  final toAdd = <XFile>[];

  for (final image in pickedResult.files) {
    // Optional format validation.
    if (allowedExtensions != null) {
      final ext = image.path.split('.').last.toLowerCase();
      if (!allowedExtensions.contains(ext)) {
        hasUnsupportedFormat = true;
        continue;
      }
    }

    // Optional file-size validation (includes existence check).
    if (maxFileSizeBytes != null) {
      final file = File(image.path);
      if (!await file.exists()) continue;
      final size = await file.length();
      if (size > maxFileSizeBytes) {
        hasOversizedImages = true;
        continue;
      }
    }

    // Deduplication.
    if (alreadySelected.any((e) => e.path == image.path) ||
        toAdd.any((e) => e.path == image.path)) {
      continue;
    }

    // Slot limit.
    if (toAdd.length >= remainingSlots) {
      showLimitNotice = true;
      break;
    }

    toAdd.add(image);
  }

  return ImagePickResult(
    toAdd: toAdd,
    caption: pickedResult.caption,
    showLimitNotice: showLimitNotice,
    hasUnsupportedFormat: hasUnsupportedFormat,
    hasOversizedImages: hasOversizedImages,
  );
}
