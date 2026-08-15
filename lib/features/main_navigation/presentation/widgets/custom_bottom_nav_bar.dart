import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:locallink/app/theme/app_colors.dart';

class CustomBottomNavBar extends StatelessWidget {
  const CustomBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.showPlusButton,
    this.onPlusTap,
    this.chatUnreadCount = 0,
    this.chatBadgePulseTick = 0,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;
  final bool showPlusButton;
  final VoidCallback? onPlusTap;
  final int chatUnreadCount;
  final int chatBadgePulseTick;

  static const Color _navBackground = AppColors.backgroundLight;
  static const Color _pageBackground = AppColors.backgroundLight;
  static const Color _accentBlue = AppColors.primary;

  Widget _buildTab({
    required String assetPath,
    required int index,
    required double tabSize,
    required double iconSize,
    required double iconLift,
    required double badgeRight,
    required double badgeTop,
    int badgeCount = 0,
    int pulseTick = 0,
  }) {
    final bool isActive = index == currentIndex;
    final bool hasBadge = badgeCount > 0;
    final String badgeText = badgeCount > 99 ? '99+' : '$badgeCount';
    return Expanded(
      child: InkResponse(
        key: ValueKey('nav_tab_$index'),
        onTap: () => onTap(index),
        child: Center(
          child: Transform.translate(
            offset: Offset(0, iconLift),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: tabSize,
                  height: tabSize,
                  decoration: BoxDecoration(
                    color: isActive ? _accentBlue : null,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Center(
                    child: SvgPicture.asset(
                      assetPath,
                      width: iconSize,
                      height: iconSize,
                    ),
                  ),
                ),
                if (hasBadge)
                  Positioned(
                    right: badgeRight,
                    top: badgeTop,
                    child: TweenAnimationBuilder<double>(
                      key: ValueKey(pulseTick),
                      tween: Tween<double>(begin: 0.72, end: 1),
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOutBack,
                      builder: (context, scale, child) {
                        return Transform.scale(scale: scale, child: child);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        constraints: const BoxConstraints(minWidth: 18),
                        decoration: BoxDecoration(
                          color: Colors.red,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          badgeText,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            height: 1.1,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPlusSpacer(double size) => SizedBox(width: size, height: size);

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isCompact = screenWidth < 380;
    final navHeight = isCompact ? 78.0 : 90.0;
    final plusSize = isCompact ? 64.0 : 75.0;
    final tabSize = isCompact ? 34.0 : 40.0;
    final iconSize = isCompact ? 24.0 : 30.0;
    final iconLift = isCompact ? -2.0 : -5.0;
    final badgeRight = isCompact ? -8.0 : -10.0;
    final badgeTop = isCompact ? -4.0 : -6.0;

    return Container(
      color: _pageBackground,
      child: SizedBox(
        height: navHeight,
        child: DecoratedBox(
          decoration: const BoxDecoration(
            color: _navBackground,
            border: Border(
              top: BorderSide(color: AppColors.borderLight, width: 1),
            ),
          ),
          child: Row(
            children: [
              _buildTab(
                assetPath: 'assets/icons/nav_map.svg',
                index: 0,
                tabSize: tabSize,
                iconSize: iconSize,
                iconLift: iconLift,
                badgeRight: badgeRight,
                badgeTop: badgeTop,
              ),
              _buildTab(
                assetPath: 'assets/icons/nav_jobs.svg',
                index: 1,
                tabSize: tabSize,
                iconSize: iconSize,
                iconLift: iconLift,
                badgeRight: badgeRight,
                badgeTop: badgeTop,
              ),
              _buildTab(
                assetPath: 'assets/icons/nav_market.svg',
                index: 2,
                tabSize: tabSize,
                iconSize: iconSize,
                iconLift: iconLift,
                badgeRight: badgeRight,
                badgeTop: badgeTop,
              ),
              if (showPlusButton) _buildPlusSpacer(plusSize),
              _buildTab(
                assetPath: 'assets/icons/nav_services.svg',
                index: 3,
                tabSize: tabSize,
                iconSize: iconSize,
                iconLift: iconLift,
                badgeRight: badgeRight,
                badgeTop: badgeTop,
              ),
              _buildTab(
                assetPath: 'assets/icons/nav_chat.svg',
                index: 4,
                tabSize: tabSize,
                iconSize: iconSize,
                iconLift: iconLift,
                badgeRight: badgeRight,
                badgeTop: badgeTop,
                badgeCount: chatUnreadCount,
                pulseTick: chatBadgePulseTick,
              ),
              _buildTab(
                assetPath: 'assets/icons/nav_profile.svg',
                index: 5,
                tabSize: tabSize,
                iconSize: iconSize,
                iconLift: iconLift,
                badgeRight: badgeRight,
                badgeTop: badgeTop,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
