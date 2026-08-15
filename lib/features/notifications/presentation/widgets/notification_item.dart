import 'package:flutter/material.dart';
import 'package:locallink/features/notifications/domain/entities/notification.dart';
import 'package:locallink/l10n/app_localizations.dart';
import 'package:locallink/shared/utils/adaptive_fonts.dart';

class NotificationItem extends StatelessWidget {
  final AppNotification notification;
  final VoidCallback? onTap;

  const NotificationItem({
    super.key,
    required this.notification,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return InkWell(
      onTap: onTap,
      child: Container(
        color: notification.isRead
            ? Colors.transparent
            : const Color(0xFF2E6DA4).withValues(alpha: 0.05),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _NotificationIcon(type: notification.type, isRead: notification.isRead),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          notification.title,
                          style: AdaptiveFonts.soraLike(
                            fontSize: 14,
                            fontWeight: notification.isRead
                                ? FontWeight.w500
                                : FontWeight.w700,
                            color: const Color(0xFF1E3552),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _formatTimeAgo(notification.createdAt, l),
                        style: AdaptiveFonts.soraLike(
                          fontSize: 11,
                          color: const Color(0xFF7A8EA4),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    notification.body,
                    style: AdaptiveFonts.soraLike(
                      fontSize: 13,
                      color: const Color(0xFF60778F),
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            if (!notification.isRead) ...[
              const SizedBox(width: 8),
              Container(
                width: 8,
                height: 8,
                margin: const EdgeInsets.only(top: 4),
                decoration: const BoxDecoration(
                  color: Color(0xFF2E6DA4),
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static String _formatTimeAgo(DateTime dt, AppLocalizations l) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return l.notifTimeNow;
    if (diff.inMinutes < 60) return l.notifTimeMinutes(diff.inMinutes);
    if (diff.inHours < 24) return l.notifTimeHours(diff.inHours);
    if (diff.inDays < 7) return l.notifTimeDays(diff.inDays);
    return l.notifTimeWeeks((diff.inDays / 7).floor());
  }
}

// ─────────────────────────────────────────────────────────────

class _NotificationIcon extends StatelessWidget {
  final String type;
  final bool isRead;

  const _NotificationIcon({required this.type, required this.isRead});

  @override
  Widget build(BuildContext context) {
    final (icon, color) = _iconForType(type);
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: color.withValues(alpha: isRead ? 0.08 : 0.14),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, size: 20, color: color),
    );
  }

  (IconData, Color) _iconForType(String type) {
    // ── Jobs ──────────────────────────────────────────────────
    if (type == 'job.hired.contractor' || type == 'job.hired') {
      return (Icons.celebration_outlined, const Color(0xFF2E6DA4));
    }
    if (type == 'job.hired.owner') {
      return (Icons.how_to_reg_outlined, const Color(0xFF2E6DA4));
    }
    if (type == 'job.applied') {
      return (Icons.assignment_ind_outlined, const Color(0xFF2E6DA4));
    }
    if (type == 'job.application.accepted') {
      return (Icons.check_circle_outline_rounded, const Color(0xFF2E9D6E));
    }
    if (type == 'job.application.rejected') {
      return (Icons.cancel_outlined, const Color(0xFFE05252));
    }
    if (type == 'job.completed') {
      return (Icons.flag_outlined, const Color(0xFF2E6DA4));
    }
    if (type.startsWith('job')) {
      return (Icons.work_outline_rounded, const Color(0xFF2E6DA4));
    }

    // ── Market ────────────────────────────────────────────────
    if (type == 'market.order.created') {
      return (Icons.add_shopping_cart_outlined, const Color(0xFF2E9D6E));
    }
    if (type == 'market.order.accepted') {
      return (Icons.check_circle_outline_rounded, const Color(0xFF2E9D6E));
    }
    if (type == 'market.order.rejected') {
      return (Icons.remove_shopping_cart_outlined, const Color(0xFFE05252));
    }
    if (type == 'market.order.completed') {
      return (Icons.shopping_bag_outlined, const Color(0xFF2E9D6E));
    }
    if (type.startsWith('market')) {
      return (Icons.storefront_outlined, const Color(0xFF2E9D6E));
    }

    // ── Services ──────────────────────────────────────────────
    if (type == 'service.booking.created') {
      return (Icons.calendar_today_outlined, const Color(0xFF7B4EA4));
    }
    if (type == 'service.booking.accepted') {
      return (Icons.event_available_outlined, const Color(0xFF7B4EA4));
    }
    if (type == 'service.booking.rejected') {
      return (Icons.event_busy_outlined, const Color(0xFFE05252));
    }
    if (type == 'service.booking.completed') {
      return (Icons.handyman_outlined, const Color(0xFF7B4EA4));
    }
    if (type.startsWith('service')) {
      return (Icons.home_repair_service_outlined, const Color(0xFF7B4EA4));
    }

    // ── Reviews ───────────────────────────────────────────────
    if (type.startsWith('review')) {
      return (Icons.star_outline_rounded, const Color(0xFFF59E0B));
    }

    // ── Chat ──────────────────────────────────────────────────
    if (type.startsWith('chat')) {
      return (Icons.chat_bubble_outline_rounded, const Color(0xFF4EA47B));
    }

    // ── Deals ─────────────────────────────────────────────────
    if (type.startsWith('deal')) {
      return (Icons.handshake_outlined, const Color(0xFF2E6DA4));
    }

    // ── System / default ──────────────────────────────────────
    if (type.startsWith('system')) {
      return (Icons.campaign_outlined, const Color(0xFF60778F));
    }

    return (Icons.notifications_outlined, const Color(0xFF60778F));
  }
}

