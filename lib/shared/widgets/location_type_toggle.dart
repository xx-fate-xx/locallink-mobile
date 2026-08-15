import 'package:flutter/material.dart';
import 'package:locallink/l10n/app_localizations.dart';
import 'package:locallink/shared/utils/adaptive_fonts.dart';

/// Toggle between static pin placement and live tracking mode.
///
/// [value] is `'static'` or `'live'`.
/// [onChanged] fires whenever the user taps to switch.
/// [disabled] greys out the widget (e.g. while submitting).
class LocationTypeToggle extends StatefulWidget {
  const LocationTypeToggle({
    super.key,
    required this.value,
    required this.onChanged,
    this.disabled = false,
  });

  final String value;
  final ValueChanged<String> onChanged;
  final bool disabled;

  @override
  State<LocationTypeToggle> createState() => _LocationTypeToggleState();
}

class _LocationTypeToggleState extends State<LocationTypeToggle>
    with SingleTickerProviderStateMixin {
  static const _bg = Color(0xFFF1F5FA);
  static const _primary = Color(0xFF2E6DA4);
  static const _border = Color(0xFFD8E2ED);
  static const _txtSub = Color(0xFF60778F);
  static const _padding = 4.0;
  static const _gap = 4.0;
  static const _duration = Duration(milliseconds: 220);

  late final AnimationController _ctrl;
  late final CurvedAnimation _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: _duration,
      value: widget.value == 'live' ? 1.0 : 0.0,
    );
    _anim = CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut);
  }

  // Trigger animation immediately on tap — do NOT wait for parent setState cycle
  void _select(String newValue) {
    if (widget.disabled) return;
    newValue == 'live' ? _ctrl.forward() : _ctrl.reverse();
    widget.onChanged(newValue);
  }

  @override
  void didUpdateWidget(LocationTypeToggle old) {
    super.didUpdateWidget(old);
    // Sync if value is changed externally (e.g. initial load / reset)
    if (old.value != widget.value) {
      final target = widget.value == 'live' ? 1.0 : 0.0;
      if ((_ctrl.value - target).abs() > 0.01) {
        widget.value == 'live' ? _ctrl.forward() : _ctrl.reverse();
      }
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return RepaintBoundary(
      child: Opacity(
      opacity: widget.disabled ? 0.5 : 1.0,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.commonLocationModeLabel,
            style: AdaptiveFonts.soraLike(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: _txtSub,
            ),
          ),
          const SizedBox(height: 8),
          if (widget.value == 'live') ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                l10n.listingLiveModerationHint,
                style: AdaptiveFonts.soraLike(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: const Color(0xFFB8860B),
                ),
              ),
            ),
          ],
          LayoutBuilder(
            builder: (context, constraints) {
              final tabWidth =
                  (constraints.maxWidth - _padding * 2 - _gap) / 2;

              return Container(
                padding: const EdgeInsets.all(_padding),
                decoration: BoxDecoration(
                  color: _bg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _border),
                ),
                child: AnimatedBuilder(
                  animation: _anim,
                  builder: (context, _) {
                    final t = _anim.value;
                    final pillLeft = t * (tabWidth + _gap);
                    return ClipRRect(
                      borderRadius: BorderRadius.circular(9),
                      child: Stack(
                      children: [
                        // ── sliding pill ─────────────────────────────────
                        Positioned(
                          left: pillLeft,
                          top: 0,
                          bottom: 0,
                          width: tabWidth,
                          child: Container(
                            decoration: BoxDecoration(
                              color: _primary,
                              borderRadius: BorderRadius.circular(9),
                            ),
                          ),
                        ),
                        // ── tap targets (on top of pill) ─────────────────
                        Row(
                          children: [
                            _Tab(
                              icon: Icons.place_outlined,
                              label: l10n.commonLocationModeStatic,
                              colorT: 1.0 - t,
                              onTap: () => _select('static'),
                            ),
                            const SizedBox(width: _gap),
                            _Tab(
                              icon: Icons.navigation_outlined,
                              label: l10n.commonLocationModeLive,
                              colorT: t,
                              onTap: () => _select('live'),
                            ),
                          ],
                        ),
                      ],
                      ), // Stack
                    ); // ClipRRect
                  },
                ),
              );
            },
          ),
          AnimatedBuilder(
            animation: _anim,
            builder: (context, _) {
              if (_anim.value < 0.01) return const SizedBox.shrink();
              return Opacity(
                opacity: _anim.value.clamp(0.0, 1.0),
                child: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(
                    children: [
                      const Icon(Icons.info_outline, size: 14, color: _primary),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          l10n.commonLocationModeLiveHint,
                          style: AdaptiveFonts.soraLike(
                            fontSize: 12,
                            fontWeight: FontWeight.w400,
                            color: _primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    ), // Opacity
    ); // RepaintBoundary
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.icon,
    required this.label,
    required this.colorT,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final double colorT; // 0.0 = unselected (#60778F), 1.0 = selected (white)
  final VoidCallback? onTap;

  static const _txtSub = Color(0xFF60778F);

  @override
  Widget build(BuildContext context) {
    final color = Color.lerp(_txtSub, Colors.white, colorT)!;
    final weight = colorT > 0.5 ? FontWeight.w600 : FontWeight.w400;

    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 5),
              Text(
                label,
                style: AdaptiveFonts.soraLike(
                  fontSize: 13,
                  fontWeight: weight,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
