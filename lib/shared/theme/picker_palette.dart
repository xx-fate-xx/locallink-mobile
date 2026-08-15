import 'package:flutter/material.dart';

// ─── App-side category colour palette ────────────────────────────────────────
// Colours are defined here in the app and are NOT read from the back-end / seeders.
// All shades are derived from the primary design token (0xFF2E6DA4) used across
// the auth / welcome pages, keeping the UI visually consistent.
class PickerPalette {
  static const Color base = Color(0xFF2E6DA4);

  static const List<List<Color>> gradients = [
    [Color(0xFF3476B0), Color(0xFF2E6DA4)],  // shade 1 — slightly lighter → base
    [Color(0xFF2E6DA4), Color(0xFF2768A1)],  // shade 2 — base → touch deeper
    [Color(0xFF3172AB), Color(0xFF2B68A3)],  // shade 3 — near base pair
    [Color(0xFF3578AE), Color(0xFF2E6DA4)],  // shade 4 — medium-light → base
    [Color(0xFF2C69A2), Color(0xFF256098)],  // shade 5 — slightly richer pair
    [Color(0xFF3374AC), Color(0xFF2C6BA5)],  // shade 6 — almost base pair
    [Color(0xFF2F6FA6), Color(0xFF2869A0)],  // shade 7 — minimal shift
  ];

  static List<Color> gradient(int index) => gradients[index % gradients.length];

  static Color chip(int index) => gradient(index).first;
}