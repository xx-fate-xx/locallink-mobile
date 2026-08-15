import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:locallink/shared/utils/adaptive_fonts.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../../l10n/app_localizations.dart';
import '../../../../../shared/widgets/full_screen_photo_viewer.dart';
import '../../../domain/entities/product_image.dart';

class PostListingPhotoItem {
  final ProductImage? existing;
  final XFile? selected;

  const PostListingPhotoItem._({this.existing, this.selected});

  const PostListingPhotoItem.existing(ProductImage image) : this._(existing: image);

  const PostListingPhotoItem.selected(XFile image) : this._(selected: image);

  bool get isExisting => existing != null;
}

class PostListingPhotoGallery extends StatelessWidget {
  final List<PostListingPhotoItem> photoItems;
  final bool isAnalyzingImages;
  final PageController pageController;
  final ValueNotifier<int> currentPhotoNotifier;
  final int maxImages;
  final VoidCallback onPickImages;
  final void Function(PostListingPhotoItem) onDeletePhoto;

  const PostListingPhotoGallery({
    super.key,
    required this.photoItems,
    required this.isAnalyzingImages,
    required this.pageController,
    required this.currentPhotoNotifier,
    required this.maxImages,
    required this.onPickImages,
    required this.onDeletePhoto,
  });

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final previewCacheWidth = (media.size.width * media.devicePixelRatio)
        .round()
        .clamp(720, 2048);
    final previewCacheHeight = (235 * media.devicePixelRatio).round().clamp(
      360,
      1600,
    );

    final hasAddSlide = photoItems.length < maxImages;
    final totalSlides = photoItems.length + (hasAddSlide ? 1 : 0);

    return SizedBox(
      height: 235,
      child: Stack(
        fit: StackFit.expand,
        children: [
          PageView.builder(
            controller: pageController,
            physics: const PageScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
            itemCount: totalSlides,
            onPageChanged: (index) => currentPhotoNotifier.value = index,
            itemBuilder: (context, index) {
              if (index < photoItems.length) {
                final item = photoItems[index];
                Widget buildImageWidget({required BoxFit fit, FilterQuality quality = FilterQuality.low, bool isBackground = false}) {
                  if (item.isExisting) {
                    return Image.network(
                      item.existing!.url,
                      fit: fit,
                      cacheWidth: previewCacheWidth,
                      cacheHeight: isBackground ? previewCacheHeight : null,
                      filterQuality: quality,
                      errorBuilder: isBackground ? null : (_, __, ___) => _buildAddPhotoSlide(context, errorMode: true),
                    );
                  } else {
                    return Image.file(
                      File(item.selected!.path),
                      fit: fit,
                      cacheWidth: previewCacheWidth,
                      cacheHeight: isBackground ? previewCacheHeight : null,
                      filterQuality: quality,
                      errorBuilder: isBackground ? null : (_, __, ___) => _buildAddPhotoSlide(context, errorMode: true),
                    );
                  }
                }
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    ImageFiltered(
                      imageFilter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                      child: buildImageWidget(fit: BoxFit.cover, isBackground: true),
                    ),
                    ColoredBox(color: Colors.black.withValues(alpha: 0.18)),
                    GestureDetector(
                      onTap: () {
                        showFullScreenPhotoViewer(
                          context: context,
                          initialIndex: index,
                          count: photoItems.length,
                          imageBuilder: (ctx, i) {
                            final it = photoItems[i];
                            return it.isExisting
                                ? Image.network(it.existing!.url, fit: BoxFit.contain)
                                : Image.file(File(it.selected!.path), fit: BoxFit.contain);
                          },
                        );
                      },
                      child: buildImageWidget(fit: BoxFit.contain, quality: FilterQuality.medium),
                    ),
                    Positioned(
                      right: 12,
                      top: 12,
                      child: _buildSlideDeleteButton(() => onDeletePhoto(item)),
                    ),
                  ],
                );
              }
              return _buildAddPhotoSlide(context);
            },
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 10,
            child: ValueListenableBuilder<int>(
              valueListenable: currentPhotoNotifier,
              builder: (context, currentIndex, _) {
                return Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(
                    totalSlides,
                    (index) => Container(
                      width: 6,
                      height: 6,
                      margin: const EdgeInsets.symmetric(horizontal: 2.5),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: index == currentIndex
                            ? Colors.white
                            : null,
                        border: Border.all(
                          color: const Color(0xFF2E6DA4),
                          width: 1,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          if (isAnalyzingImages)
            Positioned.fill(
              child: ClipRect(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 2.5, sigmaY: 2.5),
                  child: Container(
                    color: Colors.black.withOpacity(0.45),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.15),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.auto_awesome,
                              color: Colors.white,
                              size: 26,
                            ),
                          ),
                          const SizedBox(height: 12),
                          const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white70,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            AppLocalizations.of(context)!.commonAiAnalyzing,
                            style: AdaptiveFonts.soraLike(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSlideDeleteButton(VoidCallback onTap) {
    return Material(
      color: Colors.black.withValues(alpha: 0.35),
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: const SizedBox(
          width: 26,
          height: 26,
          child: Icon(Icons.close, size: 15, color: Colors.white),
        ),
      ),
    );
  }

  Widget _buildAddPhotoSlide(BuildContext context, {bool errorMode = false}) {
    return GestureDetector(
      onTap: onPickImages,
      child: Container(
        color: const Color(0xFFE8EDF5),
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFFDDE8F5),
                border: Border.all(color: const Color(0xFF2E6DA4).withValues(alpha: 0.30), width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF2E6DA4).withValues(alpha: 0.15),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: const Icon(Icons.add, size: 32, color: Color(0xFF2E6DA4)),
            ),
            const SizedBox(height: 10),
            Text(
              errorMode ? AppLocalizations.of(context)!.commonImageUnavailable : AppLocalizations.of(context)!.commonAddPhotos,
              style: AdaptiveFonts.soraLike(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF2E6DA4),
              ),
            ),
          ],
        ),
      ),
    );
  }

}
