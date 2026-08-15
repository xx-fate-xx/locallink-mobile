// ignore_for_file: avoid_classes_with_only_static_members

import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as gmaps;

import '../../data/datasources/map_remote_datasource.dart';

// ─────────────────────────────────────────────────────────────────────────────
//  Architecture: Pre-rendered global grid → tile slicing
//
//  Instead of running Gaussian KDE independently per tile (which causes seams
//  because normalization varies per tile), we render the entire visible
//  viewport into ONE contiguous RGBA buffer in a single background compute()
//  call. getTile() then just slices the appropriate 256×256 region from that
//  buffer and PNG-encodes it.
//
//  Benefits:
//    • Zero seams — adjacent tiles are adjacent bytes in one array
//    • One exact global normalisation — no approximations
//    • Correct geography — coordinate mapping done once, consistently
//    • Near-instant getTile() — memcopy + PNG encode, no KDE math
//    • No staggered flicker — all tiles complete in the same event loop tick
// ─────────────────────────────────────────────────────────────────────────────

// ─── Isolate-safe grid task ───────────────────────────────────────────────────

class _GridTask {
  final List<MapHeatPoint> points;
  final int  zoom;
  final int  tileX0, tileY0;       // top-left tile index of the render grid
  final int  gridTilesW, gridTilesH;
  final double sigmaDeg;            // Gaussian sigma in geographic degrees

  const _GridTask({
    required this.points,
    required this.zoom,
    required this.tileX0,
    required this.tileY0,
    required this.gridTilesW,
    required this.gridTilesH,
    required this.sigmaDeg,
  });
}

// ─── Global KDE render — top-level for compute() ─────────────────────────────

/// Renders every visible heatmap tile into a single RGBA buffer.
///
/// Buffer layout: row-major, width = gridTilesW×256 px, height = gridTilesH×256 px.
/// Pixel format: RGBA8888.
Uint8List _buildGlobalGrid(_GridTask task) {
  const ts = 256;
  final W  = task.gridTilesW * ts;
  final H  = task.gridTilesH * ts;

  // ── Geographic bounds of the full render grid ──────────────────────────
  final n        = math.pow(2.0, task.zoom).toDouble();
  final lonLeft  = task.tileX0 / n * 360.0 - 180.0;
  final lonRight = (task.tileX0 + task.gridTilesW) / n * 360.0 - 180.0;

  final latTopRad    = math.atan(_sinh(math.pi * (1.0 - 2.0 *  task.tileY0                    / n)));
  final latBottomRad = math.atan(_sinh(math.pi * (1.0 - 2.0 * (task.tileY0 + task.gridTilesH) / n)));
  final latTop    = latTopRad    * 180.0 / math.pi;
  final latBottom = latBottomRad * 180.0 / math.pi;

  final mercTop    = math.log(math.tan(math.pi / 4.0 + latTopRad    / 2.0));
  final mercBottom = math.log(math.tan(math.pi / 4.0 + latBottomRad / 2.0));
  final mercRange  = mercTop - mercBottom; // always positive

  // ── Kernel parameters ──────────────────────────────────────────────────
  // lonRangePerTile = 360/2^zoom is CONSTANT for all tiles at the same zoom.
  // Therefore sigmaInPixels is identical everywhere — the kernel is uniform.
  final lonRangePerTile = 360.0 / n;
  final sigmaInPixels   = (task.sigmaDeg / lonRangePerTile) * ts;
  final sigma     = sigmaInPixels.clamp(2.0, ts * 2.0);
  final kernelR   = math.min((sigma * 3.0).ceil(), math.max(W, H) ~/ 2 + 4);
  final sigma2inv = 1.0 / (2.0 * sigma * sigma);

  // Mercator latitude correction for ~41°N (Central Asia / Uzbekistan).
  // At 41°N, 1° lat ≈ 1.32× more pixels than 1° lon. Compressing dy by
  // cos(41°) ≈ 0.755 makes blobs geographically round on screen.
  const double mercScale = 0.755;

  // ── Coordinate helpers — use only this grid's own bounds ──────────────
  double lngToPx(double lon) =>
      (lon - lonLeft) / (lonRight - lonLeft) * W;

  double latToPy(double lat) {
    final latRad = lat * math.pi / 180.0;
    final merc   = math.log(math.tan(math.pi / 4.0 + latRad / 2.0));
    return (mercTop - merc) / mercRange * H;
  }

  // ── Density accumulation ───────────────────────────────────────────────
  final density = Float64List(W * H);

  // Expand acceptance bbox so points just outside the grid contribute to
  // edge pixels. 3.5× sigmaDeg is generous and avoids missing contributions.
  final expand = task.sigmaDeg * 3.5;

  for (final pt in task.points) {
    if (pt.lon < lonLeft   - expand || pt.lon > lonRight  + expand) continue;
    if (pt.lat < latBottom - expand || pt.lat > latTop    + expand) continue;

    final px = lngToPx(pt.lon);
    final py = latToPy(pt.lat);

    final minCol = math.max(0, (px - kernelR).floor());
    final maxCol = math.min(W - 1, (px + kernelR).ceil());
    final minRow = math.max(0, (py - kernelR).floor());
    final maxRow = math.min(H - 1, (py + kernelR).ceil());
    final r2     = kernelR.toDouble() * kernelR;

    for (int row = minRow; row <= maxRow; row++) {
      final dy    = row - py;
      final dyMs  = dy * mercScale;
      final dyMs2 = dyMs * dyMs;
      if (dyMs2 >= r2) continue; // skip entire row early
      for (int col = minCol; col <= maxCol; col++) {
        final dx = col - px;
        final d2 = dx * dx + dyMs2;
        if (d2 >= r2) continue;
        density[row * W + col] += math.exp(-d2 * sigma2inv) * pt.weight;
      }
    }
  }

  // ── Normalisation — total-weight-relative so colour intensity scales with ──
  // actual pin density rather than just the presence of any pins.            ──
  //                                                                           ──
  // normFactor ∈ [0.05, 1.0] is derived from the sum of all point weights:   ──
  //   • 1–2  pins  → ≈ 0.11–0.14  → faint blue/cyan at the peak pixel        ──
  //   • ~20  pins  → ≈ 0.52        → green/yellow                             ──
  //   • ~50  pins  → ≈ 0.70        → yellow/orange                            ──
  //   • 200+ pins  → ≈ 1.0         → full red                                 ──
  // Setting normRef = bufMax / normFactor means t_peak = normFactor,          ──
  // so few-pin renders stay cool and many-pin renders glow red.               ──
  double bufMax = 0.0;
  for (int i = 0; i < density.length; i++) {
    if (density[i] > bufMax) bufMax = density[i];
  }
  if (bufMax <= 0.0) return Uint8List(W * H * 4);

  final totalWeight = task.points.fold(
      0.0, (s, p) => s + p.weight.toDouble());
  final normFactor =
      (math.log(totalWeight + 1) / math.log(201)).clamp(0.05, 1.0);
  final normRef = bufMax / normFactor;
  if (normRef <= 0.0) return Uint8List(W * H * 4);

  // 5 % of bufMax as cutoff trims faint Gaussian tails (halos).
  final cutoff = bufMax * 0.05;

  // ── Color LUT → RGBA ──────────────────────────────────────────────────
  final rgba = Uint8List(W * H * 4);
  for (int i = 0; i < W * H; i++) {
    final d = density[i];
    if (d < cutoff) continue;
    final t     = (d / normRef).clamp(0.0, 1.0);
    final color = _uberColor(t);
    rgba[i * 4 + 0] = (color >> 16) & 0xFF;
    rgba[i * 4 + 1] = (color >> 8)  & 0xFF;
    rgba[i * 4 + 2] =  color        & 0xFF;
    rgba[i * 4 + 3] = (color >> 24) & 0xFF;
  }
  return rgba;
}

// ─────────────────────────────────────────────────────────────────────────────
//  Color LUT — Uber-style gradient
// ─────────────────────────────────────────────────────────────────────────────

/// Maps normalised density t ∈ [0, 1] to ARGB color.
///   0.00 → transparent blue
///   0.10 → deep blue
///   0.30 → cyan
///   0.50 → green
///   0.65 → yellow
///   0.80 → orange
///   1.00 → red (hottest)
int _uberColor(double t) {
  if (t <= 0.0) return 0;

  // Alpha: 0 → 180 over first 20% of range, then holds.
  final a = (t < 0.2 ? (t / 0.2) * 180 : 180).toInt();

  int r, g, b;
  if (t < 0.10) {
    final u = t / 0.10;
    r = 0; g = 0; b = (150 + u * 105).toInt();
  } else if (t < 0.30) {
    final u = (t - 0.10) / 0.20;
    r = 0; g = (u * 210).toInt(); b = 255;
  } else if (t < 0.50) {
    final u = (t - 0.30) / 0.20;
    r = 0; g = 210; b = (255 - u * 255).toInt();
  } else if (t < 0.65) {
    final u = (t - 0.50) / 0.15;
    r = (u * 255).toInt(); g = 210; b = 0;
  } else if (t < 0.80) {
    final u = (t - 0.65) / 0.15;
    r = 255; g = (210 - u * 110).toInt(); b = 0;
  } else {
    final u = (t - 0.80) / 0.20;
    r = 255; g = (100 - u * 100).toInt().clamp(0, 255); b = 0;
  }

  return (a << 24) | (r.clamp(0, 255) << 16) | (g.clamp(0, 255) << 8) | b.clamp(0, 255);
}

double _sinh(double x) => (math.exp(x) - math.exp(-x)) / 2.0;

// ─────────────────────────────────────────────────────────────────────────────
//  HeatmapTileProvider
// ─────────────────────────────────────────────────────────────────────────────

/// A [gmaps.TileProvider] backed by a pre-rendered RGBA buffer.
///
/// Construction via [buildAsync] runs the KDE computation once in a background
/// isolate. [getTile] slices the 256×256 region — no KDE at tile-request time,
/// so all tiles complete nearly simultaneously and there is zero flicker.
class HeatmapTileProvider extends gmaps.TileProvider {
  static const int _ts = 256;

  // Lazily-built transparent 256×256 PNG, shared across all provider instances.
  // Returned instead of TileProvider.noTile for same-zoom requests that fall
  // outside the pre-rendered buffer — this avoids the grey "missing tile"
  // placeholder that appears when panning near the buffer edge.
  static Uint8List? _cachedTransparentTile;

  final Uint8List _rgba;        // full pre-rendered RGBA buffer
  final int _tileX0, _tileY0;  // top-left tile coordinate of the grid
  final int _gridW,  _gridH;   // grid size in tiles
  final int _zoom;

  HeatmapTileProvider._({
    required Uint8List rgba,
    required int tileX0,
    required int tileY0,
    required int gridW,
    required int gridH,
    required int zoom,
  })  : _rgba   = rgba,
        _tileX0 = tileX0,
        _tileY0 = tileY0,
        _gridW  = gridW,
        _gridH  = gridH,
        _zoom   = zoom;

  /// Renders the full heatmap grid for the given viewport in a background
  /// isolate and returns a ready-to-use provider.
  ///
  /// Returns `null` if [points] is empty.
  static Future<HeatmapTileProvider?> buildAsync({
    required List<MapHeatPoint> points,
    required double swLat,
    required double swLon,
    required double neLat,
    required double neLon,
    required int zoom,
  }) async {
    if (points.isEmpty) return null;

    final scale = (1 << zoom).toDouble();

    int lonToTileX(double lon) =>
        (((lon + 180.0) / 360.0) * scale).floor().clamp(0, (1 << zoom) - 1);

    int latToTileY(double lat) {
      final latRad = lat.clamp(-85.05, 85.05) * math.pi / 180.0;
      return ((1.0 -
                  math.log(math.tan(latRad) + 1.0 / math.cos(latRad)) / math.pi) /
              2.0 *
              scale)
          .floor()
          .clamp(0, (1 << zoom) - 1);
    }

    // 1-tile border so Gaussian tails don't cut off at viewport edges.
    // Capped at 10×8 tiles (~20 MB max) to keep compute() fast enough for
    // real-time panning — sigma expansion covers the tails beyond the border.
    final tx0 = lonToTileX(swLon) - 1;
    final tx1 = lonToTileX(neLon) + 1;
    final ty0 = latToTileY(neLat) - 1; // neLat = top → smaller tileY
    final ty1 = latToTileY(swLat) + 1; // swLat = bottom → larger tileY

    final gridW = (tx1 - tx0 + 1).clamp(1, 10);
    final gridH = (ty1 - ty0 + 1).clamp(1, 8);

    debugPrint('[Heatmap] prerender ${gridW}×${gridH} tiles @ zoom $zoom '
        '≈ ${(gridW * gridH * 256 * 256 * 4 / 1024 / 1024).toStringAsFixed(1)} MB RGBA');

    final totalWeight = points.fold(0.0, (s, p) => s + p.weight.toDouble());
    final task = _GridTask(
      points:     points,
      zoom:       zoom,
      tileX0:     tx0,
      tileY0:     ty0,
      gridTilesW: gridW,
      gridTilesH: gridH,
      sigmaDeg:   _sigmaDegForZoom(zoom, totalWeight: totalWeight),
    );

    final rgba = await compute(_buildGlobalGrid, task);

    return HeatmapTileProvider._(
      rgba:   rgba,
      tileX0: tx0,
      tileY0: ty0,
      gridW:  gridW,
      gridH:  gridH,
      zoom:   zoom,
    );
  }

  /// Gaussian kernel sigma in geographic degrees, scaled by zoom level and
  /// total accumulated pin weight.
  ///
  /// For very few pins the blob is scaled down to avoid huge spherical zones:
  ///   totalWeight = 1 → 50 % of base sigma
  ///   totalWeight = 4 → 100 % of base sigma (no reduction)
  ///   totalWeight > 4 → capped at base sigma
  static double _sigmaDegForZoom(int zoom, {double totalWeight = 4.0}) {
    double base;
    if (zoom >= 14) base = 0.008;
    else if (zoom >= 13) base = 0.015;
    else if (zoom >= 12) base = 0.025;
    else if (zoom >= 11) base = 0.05;
    else if (zoom >= 10) base = 0.08;
    else if (zoom >= 8)  base = 0.15;
    else if (zoom >= 6)  base = 0.25;
    else base = 0.35;

    final sizeFactor = math.sqrt(totalWeight / 4.0).clamp(0.5, 1.0);
    return base * sizeFactor;
  }

  @override
  Future<gmaps.Tile> getTile(int x, int y, int? zoom) async {
    if (zoom == null || zoom != _zoom) return gmaps.TileProvider.noTile;

    final tx = x - _tileX0;
    final ty = y - _tileY0;
    if (tx < 0 || ty < 0 || tx >= _gridW || ty >= _gridH) {
      // Tile is at the correct zoom but outside our pre-rendered buffer
      // (user panned to the edge). Return a transparent tile so the map
      // shows through cleanly instead of a grey "missing tile" placeholder.
      final cached = _cachedTransparentTile;
      if (cached != null) return gmaps.Tile(_ts, _ts, cached);
      final pixels = Uint8List(_ts * _ts * 4); // all zeros = RGBA transparent
      final completer = Completer<ui.Image>();
      ui.decodeImageFromPixels(
          pixels, _ts, _ts, ui.PixelFormat.rgba8888, completer.complete);
      final img  = await completer.future;
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      img.dispose();
      if (data == null) return gmaps.TileProvider.noTile;
      _cachedTransparentTile = data.buffer.asUint8List();
      return gmaps.Tile(_ts, _ts, _cachedTransparentTile!);
    }

    // ── Slice the 256×256 tile region from the pre-rendered buffer ─────────
    final fullW  = _gridW * _ts;
    final pixX0  = tx * _ts;
    final pixY0  = ty * _ts;
    final slice  = Uint8List(_ts * _ts * 4);

    for (int row = 0; row < _ts; row++) {
      final srcStart = ((pixY0 + row) * fullW + pixX0) * 4;
      final dstStart = row * _ts * 4;
      slice.setRange(dstStart, dstStart + _ts * 4, _rgba, srcStart);
    }

    // ── Encode to PNG (main thread, dart:ui required) ──────────────────────
    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      slice, _ts, _ts, ui.PixelFormat.rgba8888, completer.complete,
    );
    final image    = await completer.future;
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();

    if (byteData == null) return gmaps.TileProvider.noTile;
    return gmaps.Tile(_ts, _ts, byteData.buffer.asUint8List());
  }
}



