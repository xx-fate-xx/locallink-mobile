import 'package:flutter/material.dart';

class MapOverlayTokens {
  static const double radius = 18;
  static const double buttonRadius = 16;

  static const double chipShadowBlur = 6;
  static const double cardShadowBlur = 8;

  static const double shadowOpacity = 0.06;
  static const double outlineOpacity = 0.45;
  static const double activeOutlineOpacity = 0.26;

  static const double controlSpacing = 8;
  static const double groupSpacing = 16;
  static const double chipRowHeight = 40;
  static const double chipHorizontalPadding = 13;
  static const double chipLabelFontSize = 12;
  static const double chipIconSize = 15;

  static const double searchProgressPadding = 10;
  static const double searchProgressSize = 12;

  static const double mapButtonSize = 46;
  static const double mapButtonIconSize = 22;
  static const double mapButtonLoaderSize = 22;

  static const Offset shadowOffset = Offset(0, 1);

  static BorderRadius borderRadius([double value = radius]) =>
      BorderRadius.circular(value);

  static BorderSide outline(ColorScheme colorScheme, {bool active = false}) {
    return BorderSide(
      color: active
          ? colorScheme.primary.withOpacity(activeOutlineOpacity)
          : colorScheme.outlineVariant.withOpacity(outlineOpacity),
    );
  }

  static BoxShadow shadow(ColorScheme colorScheme, {bool compact = false}) {
    return BoxShadow(
      color: colorScheme.shadow.withOpacity(shadowOpacity),
      blurRadius: compact ? chipShadowBlur : cardShadowBlur,
      offset: shadowOffset,
    );
  }
}
