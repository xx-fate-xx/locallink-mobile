import 'package:flutter/material.dart';

import '../theme/map_overlay_tokens.dart';

/// Кнопки управления локацией на карте
class LocationPicker extends StatelessWidget {
  final bool isLoadingLocation;
  final bool hasLocation;
  final VoidCallback onMyLocationPressed;
  final VoidCallback? onZoomInPressed;
  final VoidCallback? onZoomOutPressed;
  final VoidCallback? onMapLayerPressed;
  final IconData mapLayerIcon;
  final String mapLayerTooltip;

  const LocationPicker({
    super.key,
    required this.isLoadingLocation,
    required this.hasLocation,
    required this.onMyLocationPressed,
    this.onZoomInPressed,
    this.onZoomOutPressed,
    this.onMapLayerPressed,
    this.mapLayerIcon = Icons.layers_rounded,
    this.mapLayerTooltip = 'Сменить вид карты',
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Zoom controls
        if (onZoomInPressed != null || onZoomOutPressed != null) ...[
          _MapButton(
            icon: Icons.add,
            onPressed: onZoomInPressed,
            tooltip: 'Приблизить',
          ),
          const SizedBox(height: MapOverlayTokens.controlSpacing),
          _MapButton(
            icon: Icons.remove,
            onPressed: onZoomOutPressed,
            tooltip: 'Отдалить',
          ),
          const SizedBox(height: MapOverlayTokens.groupSpacing),
        ],

        if (onMapLayerPressed != null) ...[
          _MapButton(
            icon: mapLayerIcon,
            onPressed: onMapLayerPressed,
            tooltip: mapLayerTooltip,
          ),
          const SizedBox(height: MapOverlayTokens.groupSpacing),
        ],

        // My location button
        _MapButton(
          icon: hasLocation ? Icons.my_location : Icons.location_searching,
          onPressed: isLoadingLocation ? null : onMyLocationPressed,
          isLoading: isLoadingLocation,
          tooltip: 'Моя позиция',
          isPrimary: true,
        ),
      ],
    );
  }
}

class _MapButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onPressed;
  final bool isLoading;
  final String tooltip;
  final bool isPrimary;

  const _MapButton({
    required this.icon,
    required this.onPressed,
    this.isLoading = false,
    required this.tooltip,
    this.isPrimary = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isEnabled = onPressed != null;
    final backgroundColor = isPrimary
        ? (isEnabled ? colorScheme.primaryContainer : colorScheme.surfaceVariant)
        : colorScheme.surface;
    final iconColor = isPrimary
        ? (isEnabled ? colorScheme.onPrimaryContainer : colorScheme.onSurfaceVariant)
        : colorScheme.onSurface;
    final borderColor = MapOverlayTokens.outline(
      colorScheme,
      active: isPrimary,
    ).color;

    return Tooltip(
      message: tooltip,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: MapOverlayTokens.borderRadius(MapOverlayTokens.buttonRadius),
          border: Border.all(color: borderColor),
          boxShadow: [
            MapOverlayTokens.shadow(colorScheme),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          borderRadius: MapOverlayTokens.borderRadius(MapOverlayTokens.buttonRadius),
          child: InkWell(
            onTap: onPressed,
            borderRadius: MapOverlayTokens.borderRadius(MapOverlayTokens.buttonRadius),
            child: SizedBox(
              width: MapOverlayTokens.mapButtonSize,
              height: MapOverlayTokens.mapButtonSize,
              child: Center(
                child: isLoading
                    ? SizedBox(
                        width: MapOverlayTokens.mapButtonLoaderSize,
                        height: MapOverlayTokens.mapButtonLoaderSize,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation(iconColor),
                        ),
                      )
                    : Icon(
                        icon,
                        color: iconColor,
                        size: MapOverlayTokens.mapButtonIconSize,
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
