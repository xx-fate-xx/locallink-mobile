import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:locallink/l10n/app_localizations.dart';
import 'package:locallink/shared/utils/adaptive_fonts.dart';
import 'package:locallink/shared/widgets/full_screen_photo_viewer.dart';

class ProductSliderSection extends StatelessWidget {
  final List<String> images;
  final int currentImage;
  final ValueChanged<int> onPageChanged;
  final PageController controller;

  const ProductSliderSection({
    super.key,
    required this.images,
    required this.currentImage,
    required this.onPageChanged,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    if (images.isEmpty) {
      return SizedBox(
        height: 260,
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
                  border: Border.all(
                    color: const Color(0xFF2E6DA4).withOpacity(0.25),
                    width: 1.5,
                  ),
                ),
                child: const Icon(Icons.inventory_2_outlined,
                    size: 26, color: Color(0xFF2E6DA4)),
              ),
              const SizedBox(height: 10),
              Text(
                AppLocalizations.of(context)!.marketNoPhotos,
                style: AdaptiveFonts.soraLike(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: const Color(0xFF7A8EA4),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return SizedBox(
      height: 260,
      child: Stack(
        fit: StackFit.expand,
        children: [
          PageView.builder(
            controller: controller,
            physics: const PageScrollPhysics(
                parent: AlwaysScrollableScrollPhysics()),
            itemCount: images.length,
            onPageChanged: onPageChanged,
            itemBuilder: (context, index) {
              return GestureDetector(
                onTap: () => showFullScreenPhotoViewer(
                  context: context,
                  initialIndex: index,
                  count: images.length,
                  imageBuilder: (ctx, i) => CachedNetworkImage(
                    imageUrl: images[i],
                    fit: BoxFit.contain,
                  ),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Blurred background
                    ImageFiltered(
                      imageFilter:
                          ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                      child: CachedNetworkImage(
                        imageUrl: images[index],
                        fit: BoxFit.cover,
                        memCacheWidth: 200,
                        errorWidget: (_, __, ___) => const ColoredBox(
                          color: Color(0xFFDDE8F5),
                        ),
                      ),
                    ),
                    ColoredBox(
                        color: Colors.black.withOpacity(0.18)),
                    // Main image (contain)
                    CachedNetworkImage(
                      imageUrl: images[index],
                      fit: BoxFit.contain,
                      memCacheWidth: 800,
                      fadeInDuration: Duration.zero,
                      fadeOutDuration: Duration.zero,
                      placeholderFadeInDuration: Duration.zero,
                      placeholder: (_, __) => const Center(
                        child: SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white70),
                        ),
                      ),
                      errorWidget: (_, __, ___) => const Center(
                        child: Icon(Icons.broken_image_outlined,
                            color: Colors.white54, size: 40),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          // Dot indicator
          if (images.length > 1)
            Positioned(
              left: 0,
              right: 0,
              bottom: 12,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  images.length,
                  (index) => AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: index == currentImage ? 10 : 6,
                    height: 6,
                    margin: const EdgeInsets.symmetric(horizontal: 2.5),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: index == currentImage
                          ? Colors.white
                          : Colors.white.withOpacity(0.55),
                      border: index == currentImage
                          ? null
                          : Border.all(
                              color: const Color(0xFF2E6DA4),
                              width: 1,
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
}

