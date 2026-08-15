import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:locallink/app/di/injection.dart';
import 'package:locallink/app/theme/app_colors.dart';
import 'package:locallink/core/constants/api_constants.dart';
import 'package:intl/intl.dart';
import 'package:locallink/features/jobs/presentation/pages/job_details_page.dart';
import 'package:locallink/features/jobs/presentation/pages/post_job_page.dart';
import 'package:locallink/features/market/presentation/pages/post_listing_page.dart';
import 'package:locallink/features/market/presentation/pages/product_details_page.dart';
import 'package:locallink/features/services/presentation/pages/post_service_page.dart';
import 'package:locallink/features/services/presentation/pages/service_details_page.dart';
import 'package:locallink/l10n/app_localizations.dart';
import 'package:locallink/shared/services/listing_lifecycle_api.dart';
import 'package:locallink/shared/utils/adaptive_fonts.dart';
import 'package:locallink/shared/utils/listing_owner_action_handler.dart';
import 'package:locallink/shared/widgets/listing_owner_actions_button.dart';

class UserListingsPage extends StatefulWidget {
  const UserListingsPage({
    super.key,
    this.userId,
    this.isOwner = true,
  });

  /// When null and [isOwner] is true, loads `/users/me/listings`.
  final String? userId;
  final bool isOwner;

  @override
  State<UserListingsPage> createState() => _UserListingsPageState();
}

class _UserListingsPageState extends State<UserListingsPage> {
  bool _loading = true;
  String? _error;
  List<_ListingItem> _items = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = getIt<ListingLifecycleApi>();
      final raw = widget.isOwner || widget.userId == null
          ? await api.fetchMyListings()
          : await api.fetchUserListings(widget.userId!);
      if (!mounted) return;
      setState(() {
        _items = raw.map(_ListingItem.fromJson).toList(growable: false);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = getIt<ListingLifecycleApi>().messageFromError(e);
      });
    }
  }

  /// This page is opened via [Navigator.push], so detail navigation must stay
  /// on the same stack. [GoRouter.push] switches shell branches and leaves a
  /// blank screen under the imperative route.
  Future<void> _pushPage(Widget page) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => page),
    );
  }

  void _openListing(_ListingItem item) {
    switch (item.type) {
      case 'job':
        _pushPage(JobDetailsPage(jobId: item.id));
      case 'market':
        _pushPage(ProductDetailsPage(productId: item.id));
      case 'service':
        _pushPage(ServiceDetailsPage(serviceId: item.id));
      case 'note':
      case 'request':
      case 'event':
        // Pop listings first so go_router can switch to the map branch cleanly.
        Navigator.of(context).pop();
        context.push(
          '/map?focusType=${item.type}&focusId=${item.id}&focusMode=listing',
        );
      default:
        break;
    }
  }

  void _editListing(_ListingItem item) {
    switch (item.type) {
      case 'job':
        _pushPage(PostJobPage(jobId: item.id));
      case 'market':
        _pushPage(PostListingPage(productId: item.id));
      case 'service':
        _pushPage(PostServicePage(serviceId: item.id));
      default:
        _openListing(item);
    }
  }

  bool _supportsLive(_ListingItem item) =>
      item.type == 'job' || item.type == 'market' || item.type == 'service';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: Text(l10n.profileListings),
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF1E3552),
        elevation: 0,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        ElevatedButton(
                          onPressed: _load,
                          child: Text(l10n.commonRetry),
                        ),
                      ],
                    ),
                  ),
                )
              : _items.isEmpty
                  ? Center(child: Text(l10n.profileListingsEmpty))
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                        itemCount: _items.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final item = _items[index];
                          return _ListingCard(
                            item: item,
                            isOwner: widget.isOwner,
                            onTap: () => _openListing(item),
                            onEdit: () => _editListing(item),
                            supportsLive: _supportsLive(item),
                            onRefresh: _load,
                          );
                        },
                      ),
                    ),
    );
  }
}

class _ListingItem {
  const _ListingItem({
    required this.type,
    required this.id,
    required this.title,
    required this.description,
    required this.price,
    required this.currency,
    required this.imageUrl,
    required this.status,
    required this.isActive,
    required this.locationType,
    required this.liveStartedAt,
    required this.liveRequestStatus,
    required this.category,
    required this.createdAt,
    required this.views,
  });

  final String type;
  final String id;
  final String title;
  final String description;
  final double? price;
  final String currency;
  final String? imageUrl;
  final String status;
  final bool isActive;
  final String locationType;
  final DateTime? liveStartedAt;
  final String liveRequestStatus;
  final String category;
  final DateTime? createdAt;
  final int views;

  factory _ListingItem.fromJson(Map<String, dynamic> json) {
    return _ListingItem(
      type: (json['type'] as String? ?? '').toLowerCase(),
      id: '${json['id'] ?? ''}',
      title: json['title'] as String? ?? '',
      description: json['description'] as String? ?? '',
      price: (json['price'] as num?)?.toDouble(),
      currency: json['currency'] as String? ?? 'UZS',
      imageUrl: json['imageUrl'] as String? ?? json['image_url'] as String?,
      status: json['status'] as String? ?? 'ACTIVE',
      isActive: json['isActive'] as bool? ??
          (json['status'] as String? ?? '').toUpperCase() == 'ACTIVE',
      locationType: json['locationType'] as String? ?? 'static',
      liveStartedAt: json['liveStartedAt'] != null
          ? DateTime.tryParse(json['liveStartedAt'] as String)
          : null,
      liveRequestStatus: json['liveRequestStatus'] as String? ?? 'none',
      category: json['category'] as String? ?? '',
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'] as String)
          : null,
      views: (json['views'] as num?)?.toInt() ?? 0,
    );
  }
}

class _ListingCard extends StatelessWidget {
  const _ListingCard({
    required this.item,
    required this.isOwner,
    required this.onTap,
    required this.onEdit,
    required this.supportsLive,
    required this.onRefresh,
  });

  final _ListingItem item;
  final bool isOwner;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final bool supportsLive;
  final Future<void> Function() onRefresh;

  String _typeLabel(AppLocalizations l10n) {
    return switch (item.type) {
      'job' => l10n.profileStatsJobs,
      'market' => l10n.profileStatsMarket,
      'service' => l10n.profileStatsServices,
      'note' => l10n.listingTypeNote,
      'request' => l10n.listingTypeRequest,
      'event' => l10n.listingTypeEvent,
      _ => item.type,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final image = item.imageUrl?.trim();
    final resolvedImage =
        image != null && image.isNotEmpty ? ApiConstants.resolveMediaUrl(image) : null;

    final guestInactive = !isOwner && !item.isActive;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: guestInactive ? null : onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _Badge(text: _typeLabel(l10n)),
                  if (item.category.trim().isNotEmpty) ...[
                    const SizedBox(width: 6),
                    Flexible(child: _Badge(text: item.category)),
                  ],
                  const Spacer(),
                  if (isOwner && !item.isActive)
                    _Badge(
                      text: l10n.listingInactiveBadge,
                      color: const Color(0xFFF1F3F6),
                      textColor: const Color(0xFF7A838D),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              if (resolvedImage != null) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: AspectRatio(
                    aspectRatio: 2.2,
                    child: CachedNetworkImage(
                      imageUrl: resolvedImage,
                      fit: BoxFit.cover,
                      errorWidget: (_, __, ___) => Container(
                        color: const Color(0xFFF1F3F6),
                        child: const Icon(Icons.image_not_supported_outlined),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              Text(
                item.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AdaptiveFonts.soraLike(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF1E3552),
                ),
              ),
              if (item.description.trim().isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  item.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AdaptiveFonts.carmeLike(
                    text: item.description,
                    fontSize: 13,
                    color: const Color(0xFF7A838D),
                  ),
                ),
              ],
              if (item.price != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8F5E9),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${NumberFormat.decimalPattern().format(item.price)} ${item.currency}',
                    style: AdaptiveFonts.almaraiLike(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryDark,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              if (isOwner)
                ListingOwnerActionsButton(
                  isActive: item.isActive,
                  liveRequestStatus: item.liveRequestStatus,
                  isLiveActive: item.liveStartedAt != null ||
                      item.locationType == 'live',
                  supportsLive: supportsLive,
                  onChange: onEdit,
                  onRequestLive: () => handleListingRequestLive(
                    context: context,
                    type: item.type,
                    id: item.id,
                    onDone: () {
                      onRefresh();
                    },
                  ),
                  onStartApprovedLive: () => handleListingStartApprovedLive(
                    context: context,
                    type: item.type,
                    id: item.id,
                    onDone: () {
                      onRefresh();
                    },
                  ),
                  onStopLive: () => handleListingStopLive(
                    context: context,
                    type: item.type,
                    id: item.id,
                    onDone: () {
                      onRefresh();
                    },
                  ),
                  onToggleActive: () => handleListingToggleActive(
                    context: context,
                    type: item.type,
                    id: item.id,
                    currentlyActive: item.isActive,
                    onDone: () {
                      onRefresh();
                    },
                  ),
                  onDelete: () => handleListingDelete(
                    context: context,
                    type: item.type,
                    id: item.id,
                    onDone: () {
                      onRefresh();
                    },
                  ),
                )
              else if (!guestInactive)
                SizedBox(
                  width: double.infinity,
                  height: 42,
                  child: ElevatedButton(
                    onPressed: onTap,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                    child: Text(
                      l10n.commonView,
                      style: AdaptiveFonts.almaraiLike(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                )
              else
                SizedBox(
                  width: double.infinity,
                  height: 42,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F3F6),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Center(
                      child: Text(
                        l10n.listingInactiveBadge,
                        style: AdaptiveFonts.almaraiLike(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF7A838D),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({
    required this.text,
    this.color = const Color(0xFFEAF2FA),
    this.textColor = AppColors.primary,
  });

  final String text;
  final Color color;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AdaptiveFonts.soraLike(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: textColor,
        ),
      ),
    );
  }
}
