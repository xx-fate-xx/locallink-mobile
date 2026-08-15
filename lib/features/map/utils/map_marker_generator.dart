import 'dart:typed_data';
import 'dart:ui' as ui;
import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Генератор иконок маркеров для карты (программно, без PNG)
class MapMarkerGenerator {
  /// Размер маркера
  static const double markerSize = 80;

  /// Кеш сгенерированных иконок
  static final Map<String, Uint8List> _cache = {};

  /// Генерировать иконку маркера
  static Future<Uint8List> generateMarkerIcon({
    required Color color,
    required IconData icon,
    String? cacheKey,
    double size = markerSize,
    double pixelRatio = 1.0,
  }) async {
    // Проверяем кеш (ключ включает pixelRatio)
    final effectiveCacheKey =
        cacheKey != null ? '${cacheKey}_x${pixelRatio.toStringAsFixed(2)}' : null;
    if (effectiveCacheKey != null && _cache.containsKey(effectiveCacheKey)) {
      return _cache[effectiveCacheKey]!;
    }

    final physicalSize = size * pixelRatio;
    final pictureRecorder = ui.PictureRecorder();
    final canvas = Canvas(pictureRecorder);
    if (pixelRatio != 1.0) {
      canvas.scale(pixelRatio, pixelRatio);
    }
    final markerCanvasSize = Size(size, size);

    // Рисуем маркер
    _drawMarker(canvas, markerCanvasSize, color, icon);

    final picture = pictureRecorder.endRecording();
    final image = await picture.toImage(physicalSize.round(), physicalSize.round());
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    final bytes = byteData!.buffer.asUint8List();

    // Сохраняем в кеш
    if (effectiveCacheKey != null) {
      _cache[effectiveCacheKey] = bytes;
    }

    return bytes;
  }

  /// Генерировать иконку позиции пользователя
  static Future<Uint8List> generateUserLocationIcon({
    double pixelRatio = 1.0,
  }) async {
    final cacheKey = 'user_location_x${pixelRatio.toStringAsFixed(2)}';
    if (_cache.containsKey(cacheKey)) {
      return _cache[cacheKey]!;
    }

    const logicalSize = 60.0;
    final physicalSize = (logicalSize * pixelRatio).round();
    final pictureRecorder = ui.PictureRecorder();
    final canvas = Canvas(pictureRecorder);
    if (pixelRatio != 1.0) {
      canvas.scale(pixelRatio, pixelRatio);
    }

    _drawUserLocation(canvas, const Size(logicalSize, logicalSize));

    final picture = pictureRecorder.endRecording();
    final image = await picture.toImage(physicalSize, physicalSize);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    final bytes = byteData!.buffer.asUint8List();

    _cache[cacheKey] = bytes;
    return bytes;
  }

  /// Генерировать стрелочную иконку направления пользователя
  static Future<Uint8List> generateUserHeadingArrowIcon({
    double pixelRatio = 1.0,
  }) async {
    final cacheKey = 'user_heading_arrow_v5_x${pixelRatio.toStringAsFixed(2)}';
    if (_cache.containsKey(cacheKey)) {
      return _cache[cacheKey]!;
    }

    const logicalSize = 82.0;
    final physicalSize = (logicalSize * pixelRatio).round();
    final pictureRecorder = ui.PictureRecorder();
    final canvas = Canvas(pictureRecorder);
    if (pixelRatio != 1.0) {
      canvas.scale(pixelRatio, pixelRatio);
    }

    _drawUserHeadingArrow(canvas, const Size(logicalSize, logicalSize));

    final picture = pictureRecorder.endRecording();
    final image = await picture.toImage(physicalSize, physicalSize);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    final bytes = byteData!.buffer.asUint8List();

    _cache[cacheKey] = bytes;
    return bytes;
  }

  /// Рисование маркера
  static void _drawMarker(
    Canvas canvas,
    Size size,
    Color color,
    IconData icon,
  ) {
    final center = Offset(size.width / 2, size.height / 2 - 8);

    // Тень
    final shadowPaint = Paint()
      ..color = Colors.black.withOpacity(0.3)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);

    canvas.drawCircle(Offset(center.dx, center.dy + 4), 20, shadowPaint);

    // Основной круг
    final mainPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    canvas.drawCircle(center, 22, mainPaint);

    // Белый ободок
    final borderPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;

    canvas.drawCircle(center, 22, borderPaint);

    // Указатель (нижний треугольник)
    final pointerPath = Path()
      ..moveTo(center.dx - 12, center.dy + 16)
      ..lineTo(center.dx + 12, center.dy + 16)
      ..lineTo(center.dx, center.dy + 36)
      ..close();

    canvas.drawPath(pointerPath, mainPaint);

    // Белый круг внутри
    final iconBgPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    canvas.drawCircle(center, 14, iconBgPaint);

    // Рисуем иконку
    final textPainter = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
          fontSize: 18,
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
          color: color,
        ),
      ),
      textDirection: TextDirection.ltr,
    );
    textPainter.layout();
    textPainter.paint(
      canvas,
      Offset(
        center.dx - textPainter.width / 2,
        center.dy - textPainter.height / 2,
      ),
    );
  }

  /// Рисование позиции пользователя
  static void _drawUserLocation(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);

    // Внешний круг (синий полупрозрачный)
    final outerPaint = Paint()
      ..color = const Color(0xFF3473B1).withOpacity(0.2)
      ..style = PaintingStyle.fill;

    canvas.drawCircle(center, 28, outerPaint);

    // Пульсирующий круг
    final pulsePaint = Paint()
      ..color = const Color(0xFF3473B1).withOpacity(0.1)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    canvas.drawCircle(center, 24, pulsePaint);

    // Белый ободок
    final whiteBorderPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    canvas.drawCircle(center, 14, whiteBorderPaint);

    // Синяя точка в центре
    final bluePaint = Paint()
      ..color = const Color(0xFF3473B1)
      ..style = PaintingStyle.fill;

    canvas.drawCircle(center, 10, bluePaint);

    // Белая точка в центре (блик)
    final whiteDotPaint = Paint()
      ..color = Colors.white.withOpacity(0.8)
      ..style = PaintingStyle.fill;

    canvas.drawCircle(Offset(center.dx - 2, center.dy - 2), 3, whiteDotPaint);
  }

  static void _drawUserHeadingArrow(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const baseColor = Color(0xFF3573B1);

    final haloPaint = Paint()
      ..color = baseColor.withOpacity(0.16)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, 27.5, haloPaint);

    final pointerShadow = Paint()
      ..color = Colors.black.withOpacity(0.24)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);

    final frontFace = Path()
      ..moveTo(center.dx, center.dy - 23)
      ..lineTo(center.dx + 14, center.dy + 10)
      ..lineTo(center.dx, center.dy + 4.6)
      ..lineTo(center.dx - 14, center.dy + 10)
      ..close();

    final leftFace = Path()
      ..moveTo(center.dx, center.dy + 4.6)
      ..lineTo(center.dx - 14, center.dy + 10)
      ..lineTo(center.dx - 7.2, center.dy + 16.4)
      ..close();

    final rightFace = Path()
      ..moveTo(center.dx, center.dy + 4.6)
      ..lineTo(center.dx + 14, center.dy + 10)
      ..lineTo(center.dx + 7.2, center.dy + 16.4)
      ..close();

    canvas.save();
    canvas.translate(0, 1.4);
    canvas.drawPath(frontFace, pointerShadow);
    canvas.drawPath(leftFace, pointerShadow);
    canvas.drawPath(rightFace, pointerShadow);
    canvas.restore();

    final frontPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[Color(0xFFB8D8F2), Color(0xFF74A9D6)],
      ).createShader(Rect.fromLTWH(center.dx - 14, center.dy - 23, 28, 34));
    canvas.drawPath(frontFace, frontPaint);

    final leftPaint = Paint()..color = const Color(0xFF5F93BF);
    final rightPaint = Paint()..color = const Color(0xFF8ABBE4);
    canvas.drawPath(leftFace, leftPaint);
    canvas.drawPath(rightFace, rightPaint);

    final edgePaint = Paint()
      ..color = Colors.white.withOpacity(0.9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    canvas.drawPath(frontFace, edgePaint);

    final specularPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          Colors.white.withOpacity(0.95),
          Colors.white.withOpacity(0.0),
        ],
      ).createShader(Rect.fromLTWH(center.dx - 2.6, center.dy - 19, 5.2, 12));
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(center.dx - 2.2, center.dy - 18.2, 4.4, 10.8),
        const Radius.circular(2.8),
      ),
      specularPaint,
    );

    final pivotOuter = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(center.dx, center.dy + 4.6), 3.4, pivotOuter);

    final pivotInner = Paint()
      ..color = const Color(0xFF6FA4D2)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(center.dx, center.dy + 4.6), 1.8, pivotInner);
  }

  /// Generates a small "Current listing" label bitmap shown above the origin
  /// pin in the similar-listings map view.
  static Future<Uint8List> generateCurrentListingLabel({
    String text = 'Current listing',
    double pixelRatio = 1.0,
  }) async {
    final cacheKey = 'current_listing_label_v1_x${pixelRatio.toStringAsFixed(2)}_$text';
    if (_cache.containsKey(cacheKey)) {
      return _cache[cacheKey]!;
    }

    const fontSize = 11.0;
    const paddingH = 8.0;
    const paddingV = 4.0;
    const cornerRadius = 6.0;
    const arrowH = 6.0;

    final textPainter = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
      textDirection: TextDirection.ltr,
    );
    textPainter.layout();

    final bubbleW = textPainter.width + paddingH * 2;
    final bubbleH = textPainter.height + paddingV * 2;
    final totalH = bubbleH + arrowH;
    final totalW = bubbleW;

    final pictureRecorder = ui.PictureRecorder();
    final canvas = Canvas(pictureRecorder);
    if (pixelRatio != 1.0) {
      canvas.scale(pixelRatio, pixelRatio);
    }

    final bgPaint = Paint()
      ..color = const Color(0xFF3473B1)
      ..style = PaintingStyle.fill;

    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, bubbleW, bubbleH),
      const Radius.circular(cornerRadius),
    );
    canvas.drawRRect(rrect, bgPaint);

    // Small downward triangle (arrow)
    final arrowPath = Path()
      ..moveTo(bubbleW / 2 - arrowH, bubbleH)
      ..lineTo(bubbleW / 2 + arrowH, bubbleH)
      ..lineTo(bubbleW / 2, bubbleH + arrowH)
      ..close();
    canvas.drawPath(arrowPath, bgPaint);

    textPainter.paint(canvas, const Offset(paddingH, paddingV));

    final picture = pictureRecorder.endRecording();
    final image = await picture.toImage(
      (totalW * pixelRatio).ceil(),
      (totalH * pixelRatio).ceil(),
    );
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    final bytes = byteData!.buffer.asUint8List();

    _cache[cacheKey] = bytes;
    return bytes;
  }

  /// Генерировать иконку с числом (для кластера)
  static Future<Uint8List> generateClusterIcon({
    required int count,
    required Color color,
    String? cacheKey,
    double pixelRatio = 1.0,
  }) async {
    final baseKey = cacheKey ?? 'cluster_$count';
    final key = '${baseKey}_x${pixelRatio.toStringAsFixed(2)}';
    if (_cache.containsKey(key)) {
      return _cache[key]!;
    }

    const logicalSize = 60.0;
    final physicalSize = (logicalSize * pixelRatio).round();
    final pictureRecorder = ui.PictureRecorder();
    final canvas = Canvas(pictureRecorder);
    if (pixelRatio != 1.0) {
      canvas.scale(pixelRatio, pixelRatio);
    }

    _drawCluster(canvas, const Size(logicalSize, logicalSize), count, color);

    final picture = pictureRecorder.endRecording();
    final image = await picture.toImage(physicalSize, physicalSize);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    final bytes = byteData!.buffer.asUint8List();

    _cache[key] = bytes;
    return bytes;
  }

  /// Рисование кластера
  static void _drawCluster(Canvas canvas, Size size, int count, Color color) {
    final center = Offset(size.width / 2, size.height / 2);

    // Тень
    final shadowPaint = Paint()
      ..color = Colors.black.withOpacity(0.2)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);

    canvas.drawCircle(Offset(center.dx, center.dy + 2), 24, shadowPaint);

    // Основной круг
    final mainPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    canvas.drawCircle(center, 24, mainPaint);

    // Белый ободок
    final borderPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;

    canvas.drawCircle(center, 24, borderPaint);

    // Текст с числом — for the fixed quantized buckets we show the bucket
    // value directly (e.g. "5", "25", "200"). For values that aren't exact
    // "nice" numbers we fall back to the plain count.
    final countText = count.toString();
    final textPainter = TextPainter(
      text: TextSpan(
        text: countText,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
      ),
      textDirection: TextDirection.ltr,
    );
    textPainter.layout();
    textPainter.paint(
      canvas,
      Offset(
        center.dx - textPainter.width / 2,
        center.dy - textPainter.height / 2,
      ),
    );
  }

  /// Очистить кеш
  static void clearCache() {
    _cache.clear();
  }
}
