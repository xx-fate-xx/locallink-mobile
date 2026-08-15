import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../domain/entities/service_category.dart';
import '../../../../../shared/theme/picker_palette.dart';
import '../../../../../shared/utils/adaptive_fonts.dart';

class ServiceCategoryCard extends StatelessWidget {
  final ServiceCategory category;
  final int colorIndex;
  final VoidCallback onTap;

  const ServiceCategoryCard({
    super.key,
    required this.category,
    this.colorIndex = 0,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(minHeight: 120),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 26),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: PickerPalette.gradient(colorIndex),
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF2E6DA4).withValues(alpha: 0.22),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              category.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AdaptiveFonts.coinyLike(
                text: category.name,
                fontSize: 22,
                color: Colors.white,
                height: 1.1,
              ),
            ),
            if (category.description.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                category.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AdaptiveFonts.soraLike(
                  text: category.description,
                  fontSize: 13,
                  color: Colors.white.withValues(alpha: 0.80),
                  height: 1.45,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class ServiceCategoryChip extends StatelessWidget {
  final ServiceCategory category;
  final int colorIndex;
  final VoidCallback? onTap;

  const ServiceCategoryChip({
    super.key,
    required this.category,
    this.colorIndex = 0,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: PickerPalette.gradient(colorIndex),
          ),
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF2E6DA4).withValues(alpha: 0.16),
              blurRadius: 6,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Text(
              category.name,
              style: AdaptiveFonts.coinyLike(
                text: category.name,
                fontSize: 13,
                color: Colors.white,
                height: 1.2,
              ),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ),
    );
  }
}