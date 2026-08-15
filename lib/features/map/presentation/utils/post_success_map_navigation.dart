import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:locallink/app/router/route_names.dart';
import 'package:locallink/features/jobs/domain/entities/job.dart';
import 'package:locallink/features/map/domain/entities/location.dart';
import 'package:locallink/features/map/domain/entities/map_marker.dart';
import 'package:locallink/features/market/domain/entities/listing_type.dart';
import 'package:locallink/features/market/domain/entities/product.dart';
import 'package:locallink/features/services/domain/entities/service.dart';
import 'package:locallink/features/map/presentation/bloc/map_markers_bloc.dart';
import 'package:locallink/features/map/presentation/bloc/map_markers_event.dart';
import 'package:locallink/app/di/injection.dart';

/// After a successful post, open the map with the new listing card selected.
void navigateToPostedListingOnMap({
  required BuildContext context,
  required MapMarker marker,
}) {
  getIt<MapMarkersBloc>().add(MapMarkersRefreshRequested(force: true));

  final lat = marker.latitude;
  final lon = marker.longitude;
  final uri = Uri(
    path: RouteNames.map,
    queryParameters: {
      'lat': lat.toStringAsFixed(6),
      'lon': lon.toStringAsFixed(6),
      'focusType': marker.type.value,
      'focusId': marker.id.toString(),
      'focusMode': 'listing',
    },
  );

  context.go(uri.toString(), extra: <String, dynamic>{
    'focusMarker': marker,
  });
}

MapMarker mapMarkerFromJob(Job job) {
  final imageUrl = job.images.isNotEmpty ? job.images.first.url : null;
  return MapMarker(
    id: int.tryParse(job.id) ?? 0,
    type: MarkerType.job,
    title: job.title,
    description: job.description,
    location: Location(
      latitude: job.latitude ?? 0,
      longitude: job.longitude ?? 0,
    ),
    price: job.price,
    category: job.aiBadgeLabel.isNotEmpty ? job.aiBadgeLabel : job.categoryName,
    imageUrl: imageUrl,
    imageUrls: job.images.map((e) => e.url).whereType<String>().toList(),
    authorName: job.ownerName,
    authorAvatar: job.ownerAvatarUrl,
    authorId: int.tryParse(job.ownerId ?? ''),
    createdAt: job.createdAt,
    isActive: job.status.toUpperCase() == 'ACTIVE',
    locationType: job.locationType,
    liveIsPaused: job.liveIsPaused,
    isMine: true,
  );
}

MapMarker mapMarkerFromProduct(Product product) {
  final imageUrl = product.images.isNotEmpty ? product.images.first.url : null;
  return MapMarker(
    id: int.tryParse(product.id) ?? 0,
    type: MarkerType.product,
    title: product.title,
    description: product.description,
    location: Location(
      latitude: product.latitude ?? 0,
      longitude: product.longitude ?? 0,
    ),
    price: product.price,
    category: product.aiBadge,
    imageUrl: imageUrl,
    imageUrls: product.images.map((e) => e.url).toList(growable: false),
    authorName: product.ownerName,
    authorAvatar: product.ownerAvatarUrl,
    authorId: int.tryParse(product.ownerId ?? ''),
    createdAt: product.createdAt,
    isActive: product.status.toUpperCase() == 'ACTIVE',
    listingType: product.listingType.apiValue,
    locationType: product.locationType,
    liveIsPaused: product.liveIsPaused,
    isMine: true,
  );
}

MapMarker mapMarkerFromService(Service service) {
  final imageUrl = service.images.isNotEmpty ? service.images.first : null;
  return MapMarker(
    id: int.tryParse(service.id) ?? 0,
    type: MarkerType.service,
    title: service.title,
    description: service.description,
    location: Location(
      latitude: service.latitude ?? 0,
      longitude: service.longitude ?? 0,
    ),
    price: service.price,
    category: service.aiBadge,
    imageUrl: imageUrl,
    imageUrls: List<String>.from(service.images),
    authorName: service.ownerName,
    authorAvatar: service.ownerAvatarUrl,
    authorId: int.tryParse(service.ownerId ?? ''),
    createdAt: service.createdAt,
    isActive: service.status.toUpperCase() == 'ACTIVE',
    locationType: service.locationType,
    liveIsPaused: service.liveIsPaused,
    isMine: true,
  );
}
