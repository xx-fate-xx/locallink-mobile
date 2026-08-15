import 'package:flutter/material.dart';
import 'package:locallink/app/theme/app_colors.dart';
import 'package:locallink/l10n/app_localizations.dart';
import 'package:locallink/shared/utils/adaptive_fonts.dart';

/// Full-width "Edit" control with an anchored dropdown for owner listing actions.
class ListingOwnerActionsButton extends StatefulWidget {
  const ListingOwnerActionsButton({
    super.key,
    required this.isActive,
    required this.liveRequestStatus,
    required this.isLiveActive,
    required this.onChange,
    required this.onRequestLive,
    required this.onToggleActive,
    required this.onDelete,
    this.onStartApprovedLive,
    this.onStopLive,
    this.supportsLive = true,
  });

  final bool isActive;
  final String liveRequestStatus; // none | pending | approved | rejected
  final bool isLiveActive;
  final VoidCallback onChange;
  final VoidCallback onRequestLive;
  final VoidCallback onToggleActive;
  final VoidCallback onDelete;
  final VoidCallback? onStartApprovedLive;
  final VoidCallback? onStopLive;
  final bool supportsLive;

  @override
  State<ListingOwnerActionsButton> createState() =>
      _ListingOwnerActionsButtonState();
}

class _ListingOwnerActionsButtonState extends State<ListingOwnerActionsButton> {
  final LayerLink _layerLink = LayerLink();
  OverlayEntry? _overlayEntry;
  bool _open = false;

  @override
  void dispose() {
    _removeOverlay();
    super.dispose();
  }

  void _removeOverlay() {
    _overlayEntry?.remove();
    _overlayEntry = null;
    _open = false;
  }

  void _toggleMenu() {
    if (_open) {
      setState(_removeOverlay);
      return;
    }
    final overlay = Overlay.of(context);
    final box = context.findRenderObject() as RenderBox?;
    final width = box?.size.width ?? MediaQuery.sizeOf(context).width - 48;

    _overlayEntry = OverlayEntry(
      builder: (ctx) {
        final l10n = AppLocalizations.of(context)!;
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: () {
                  _removeOverlay();
                  setState(() {});
                },
              ),
            ),
            CompositedTransformFollower(
              link: _layerLink,
              showWhenUnlinked: false,
              offset: const Offset(0, 48),
              child: Material(
                color: Colors.transparent,
                child: SizedBox(
                  width: width,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE1E5EA)),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x1A1E3552),
                          blurRadius: 18,
                          offset: Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _MenuRow(
                          icon: Icons.edit_outlined,
                          label: l10n.listingActionChange,
                          onTap: () {
                            _removeOverlay();
                            setState(() {});
                            widget.onChange();
                          },
                        ),
                        if (widget.supportsLive) _buildLiveRow(l10n),
                        _MenuRow(
                          icon: widget.isActive
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          label: widget.isActive
                              ? l10n.listingActionDisable
                              : l10n.listingActionEnable,
                          onTap: () {
                            _removeOverlay();
                            setState(() {});
                            widget.onToggleActive();
                          },
                        ),
                        _MenuRow(
                          icon: Icons.delete_outline_rounded,
                          label: l10n.listingActionDelete,
                          danger: true,
                          onTap: () {
                            _removeOverlay();
                            setState(() {});
                            widget.onDelete();
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );

    overlay.insert(_overlayEntry!);
    setState(() => _open = true);
  }

  Widget _buildLiveRow(AppLocalizations l10n) {
    final status = widget.liveRequestStatus.trim().toLowerCase();
    if (widget.isLiveActive) {
      return _MenuRow(
        icon: Icons.stop_circle_outlined,
        label: l10n.liveTrackingStopButton,
        onTap: () {
          _removeOverlay();
          setState(() {});
          widget.onStopLive?.call();
        },
      );
    }
    if (status == 'pending') {
      return _MenuRow(
        icon: Icons.hourglass_top_rounded,
        label: l10n.listingLivePending,
        enabled: false,
        onTap: () {},
      );
    }
    if (status == 'approved') {
      return _MenuRow(
        icon: Icons.play_circle_outline,
        label: l10n.liveTrackingStartButton,
        onTap: () {
          _removeOverlay();
          setState(() {});
          (widget.onStartApprovedLive ?? widget.onRequestLive)();
        },
      );
    }
    return _MenuRow(
      icon: Icons.my_location_outlined,
      label: l10n.listingLiveRequest,
      onTap: () {
        _removeOverlay();
        setState(() {});
        widget.onRequestLive();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return CompositedTransformTarget(
      link: _layerLink,
      child: SizedBox(
        width: double.infinity,
        height: 42,
        child: ElevatedButton(
          onPressed: _toggleMenu,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                l10n.commonEdit,
                style: AdaptiveFonts.almaraiLike(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                _open ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
    this.enabled = true,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final color = !enabled
        ? const Color(0xFF9AA6B2)
        : danger
            ? const Color(0xFFD32F2F)
            : const Color(0xFF1E3552);

    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: AdaptiveFonts.almaraiLike(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
