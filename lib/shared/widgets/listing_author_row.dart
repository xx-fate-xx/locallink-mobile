import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/router/route_names.dart';
import '../../app/theme/app_colors.dart';
import '../../core/constants/api_constants.dart';
import '../utils/adaptive_fonts.dart';

/// Tappable author row for listing detail pages.
/// Shows avatar + name; navigates to [PublicUserProfilePage] on tap.
class ListingAuthorRow extends StatelessWidget {
  final String? ownerId;
  final String ownerName;
  final String? ownerAvatarUrl;

  const ListingAuthorRow({
    super.key,
    required this.ownerId,
    required this.ownerName,
    required this.ownerAvatarUrl,
  });

  @override
  Widget build(BuildContext context) {
    final parsedId = ownerId != null ? int.tryParse(ownerId!) : null;
    final canTap = parsedId != null;

    return GestureDetector(
      onTap: canTap
          ? () => context.push(RouteNames.getUserProfilePath(parsedId))
          : null,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Avatar(url: ownerAvatarUrl, name: ownerName),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              ownerName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AdaptiveFonts.soraLike(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: canTap ? AppColors.primary : const Color(0xFF1E3552),
              ),
            ),
          ),
          if (canTap) ...[
            const SizedBox(width: 2),
            const Icon(
              Icons.chevron_right,
              size: 16,
              color: AppColors.primary,
            ),
          ],
        ],
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  final String? url;
  final String name;

  const _Avatar({required this.url, required this.name});

  @override
  Widget build(BuildContext context) {
    final resolvedUrl =
        url != null && url!.isNotEmpty ? ApiConstants.resolveMediaUrl(url!) : null;

    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.primary.withOpacity(0.12),
      ),
      clipBehavior: Clip.hardEdge,
      child: resolvedUrl != null
          ? CachedNetworkImage(
              imageUrl: resolvedUrl,
              fit: BoxFit.cover,
              errorWidget: (_, __, ___) => _initials(name),
            )
          : _initials(name),
    );
  }

  Widget _initials(String name) {
    return Center(
      child: Text(
        name.isNotEmpty ? name[0].toUpperCase() : '?',
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: AppColors.primary,
        ),
      ),
    );
  }
}
