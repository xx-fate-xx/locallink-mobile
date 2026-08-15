import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:locallink/shared/utils/adaptive_fonts.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';

const Color _brandBlue = Color(0xFF3A76B2);

Future<void> showPlusActionsSheet(
  BuildContext context, {
  double? initialLatitude,
  double? initialLongitude,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    builder: (_) => _PlusActionsSheet(
      initialLatitude: initialLatitude,
      initialLongitude: initialLongitude,
    ),
  );
}

class _PlusActionsSheet extends StatelessWidget {
  const _PlusActionsSheet({
    this.initialLatitude,
    this.initialLongitude,
  });

  final double? initialLatitude;
  final double? initialLongitude;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final actions = _buildPostActions(l10n);
    final maxHeight = MediaQuery.of(context).size.height * 0.82;
    return SizedBox(
      height: maxHeight,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 44,
              height: 5,
              decoration: BoxDecoration(
                color: AppColors.grey300,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
              child: Text(
                l10n.plusSheetSubtitle,
                style: GoogleFonts.balsamiqSans(
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                  color: AppColors.textSecondaryLight,
                ),
              ),
            ),
            const SizedBox(height: 8),
            const Divider(height: 1, color: AppColors.dividerLight),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(0, 0, 0, 12),
                itemCount: actions.length,
                separatorBuilder: (_, __) => const Divider(
                  height: 1,
                  indent: 56,
                  endIndent: 16,
                  color: AppColors.dividerLight,
                ),
                itemBuilder: (context, index) {
                  final action = actions[index];
                  return _PostActionTile(
                    action: action,
                    onTap: () => _openAction(context, action),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openAction(BuildContext context, _PostAction action) {
    Navigator.of(context).pop();

    final isAuthenticated = context.read<AuthBloc>().state is AuthAuthenticated;
    if (!isAuthenticated) {
      context.go(RouteNames.profile);
      return;
    }

    String route = action.route;
    final sourceSep = route.contains('?') ? '&' : '?';
    route = '$route${sourceSep}source=map';
    if (initialLatitude != null && initialLongitude != null) {
      final sep = route.contains('?') ? '&' : '?';
      route = '$route${sep}lat=$initialLatitude&lon=$initialLongitude';
    }

    GoRouter.of(context).push(route);
  }
}

class _PostActionTile extends StatelessWidget {
  const _PostActionTile({required this.action, required this.onTap});

  final _PostAction action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: false,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      onTap: onTap,
      leading: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: _brandBlue.withOpacity(0.12),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: _brandBlue.withOpacity(0.28)),
        ),
        child: Icon(action.icon, size: 22, color: _brandBlue),
      ),
      title: Text(
        action.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AdaptiveFonts.coinyLike(
          fontSize: 17,
          color: AppColors.textSecondaryLight,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        action.subtitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: GoogleFonts.balsamiqSans(
          fontSize: 13,
          fontWeight: FontWeight.w400,
          color: AppColors.textSecondaryLight,
        ),
      ),
      trailing: const Icon(
        Icons.arrow_forward_ios_rounded,
        size: 16,
        color: _brandBlue,
      ),
    );
  }
}

class _PostAction {
  const _PostAction({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.route,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final String route;
}

List<_PostAction> _buildPostActions(AppLocalizations l10n) => [
  _PostAction(
    title: l10n.plusPostJobTitle,
    subtitle: l10n.plusPostJobSubtitle,
    icon: Icons.work_rounded,
    route: RouteNames.postJob,
  ),
  _PostAction(
    title: l10n.plusSellItemTitle,
    subtitle: l10n.plusSellItemSubtitle,
    icon: Icons.storefront_rounded,
    route: '${RouteNames.postProduct}?listingType=sell',
  ),
  _PostAction(
    title: l10n.plusRequestBuyTitle,
    subtitle: l10n.plusRequestBuySubtitle,
    icon: Icons.shopping_bag_rounded,
    route: '${RouteNames.postProduct}?listingType=buy&isRequest=true',
  ),
  _PostAction(
    title: l10n.plusPostFreeTitle,
    subtitle: l10n.plusPostFreeSubtitle,
    icon: Icons.redeem_rounded,
    route: '${RouteNames.postProduct}?listingType=free',
  ),
  _PostAction(
    title: l10n.plusRequestFreeTitle,
    subtitle: l10n.plusRequestFreeSubtitle,
    icon: Icons.volunteer_activism_rounded,
    route: '${RouteNames.postProduct}?listingType=free&isRequest=true',
  ),
  _PostAction(
    title: l10n.plusPostServiceTitle,
    subtitle: l10n.plusPostServiceSubtitle,
    icon: Icons.handyman_rounded,
    route: RouteNames.postService,
  ),
  _PostAction(
    title: l10n.plusPostRequestTitle,
    subtitle: l10n.plusPostRequestSubtitle,
    icon: Icons.campaign_rounded,
    route: RouteNames.postRequest,
  ),
  _PostAction(
    title: l10n.plusPostNoteTitle,
    subtitle: l10n.plusPostNoteSubtitle,
    icon: Icons.edit_note_rounded,
    route: RouteNames.postNote,
  ),
  _PostAction(
    title: l10n.plusPostEventTitle,
    subtitle: l10n.plusPostEventSubtitle,
    icon: Icons.event_rounded,
    route: RouteNames.postEvent,
  ),
];
