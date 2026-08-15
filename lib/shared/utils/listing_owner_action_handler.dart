import 'package:flutter/material.dart';
import 'package:locallink/app/di/injection.dart';
import 'package:locallink/l10n/app_localizations.dart';
import 'package:locallink/shared/services/listing_lifecycle_api.dart';
import 'package:locallink/shared/services/live_listing_manager.dart';

Future<void> handleListingRequestLive({
  required BuildContext context,
  required String type,
  required String id,
  required VoidCallback onDone,
}) async {
  final l10n = AppLocalizations.of(context)!;
  try {
    await getIt<ListingLifecycleApi>().requestLiveTracking(type: type, id: id);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.listingLiveRequestSent)),
    );
    onDone();
  } catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(getIt<ListingLifecycleApi>().messageFromError(e))),
    );
  }
}

Future<void> handleListingStartApprovedLive({
  required BuildContext context,
  required String type,
  required String id,
  required VoidCallback onDone,
}) async {
  try {
    await getIt<LiveListingManager>().dioClient.dio.post<void>(
      '/listings/$type/$id/start-live-tracking',
    );
    getIt<LiveListingManager>().start(type: type, id: id);
    onDone();
  } catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(getIt<ListingLifecycleApi>().messageFromError(e))),
    );
  }
}

Future<void> handleListingStopLive({
  required BuildContext context,
  required String type,
  required String id,
  required VoidCallback onDone,
}) async {
  try {
    getIt<LiveListingManager>().stop(type: type, id: id);
    await getIt<LiveListingManager>().dioClient.dio.post<void>(
      '/listings/$type/$id/stop-live-tracking',
    );
    onDone();
  } catch (_) {
    onDone();
  }
}

Future<void> handleListingToggleActive({
  required BuildContext context,
  required String type,
  required String id,
  required bool currentlyActive,
  required VoidCallback onDone,
}) async {
  final l10n = AppLocalizations.of(context)!;
  final next = currentlyActive ? 'INACTIVE' : 'ACTIVE';
  try {
    await getIt<ListingLifecycleApi>().setPublicationStatus(
      type: type,
      id: id,
      status: next,
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          currentlyActive ? l10n.listingDisabledSnack : l10n.listingEnabledSnack,
        ),
      ),
    );
    onDone();
  } catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(getIt<ListingLifecycleApi>().messageFromError(e))),
    );
  }
}

Future<void> handleListingDelete({
  required BuildContext context,
  required String type,
  required String id,
  required VoidCallback onDone,
}) async {
  final l10n = AppLocalizations.of(context)!;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l10n.listingDeleteConfirmTitle),
      content: Text(l10n.listingDeleteConfirmBody),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(l10n.commonCancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          style: TextButton.styleFrom(foregroundColor: const Color(0xFFD32F2F)),
          child: Text(l10n.listingActionDelete),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;

  try {
    await getIt<ListingLifecycleApi>().deleteListing(type: type, id: id);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.listingDeletedSnack)),
    );
    onDone();
  } catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(getIt<ListingLifecycleApi>().messageFromError(e))),
    );
  }
}
