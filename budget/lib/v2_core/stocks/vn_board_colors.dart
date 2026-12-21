import 'package:flutter/material.dart';

/// Official Vietnam stock board color semantics (HOSE/HNX/UPCOM):
/// - Ceiling (Trần): Purple
/// - Gain (Tăng): Green
/// - Reference (Tham chiếu): Yellow / Amber
/// - Loss (Giảm): Red
/// - Floor (Sàn): Cyan
class VnBoardColors {
  const VnBoardColors._();

  static Color ceiling(Brightness brightness) => brightness == Brightness.dark
      ? const Color(0xFFC084FC)
      : const Color(0xFF9333EA);

  static Color gain(Brightness brightness) => brightness == Brightness.dark
      ? const Color(0xFF22C55E)
      : const Color(0xFF15803D);

  static Color reference(Brightness brightness) => brightness == Brightness.dark
      ? const Color(0xFFFACC15)
      : const Color(0xFFB45309);

  static Color loss(Brightness brightness) => brightness == Brightness.dark
      ? const Color(0xFFEF4444)
      : const Color(0xFFDC2626);

  static Color floor(Brightness brightness) => brightness == Brightness.dark
      ? const Color(0xFF22D3EE)
      : const Color(0xFF0891B2);

  static Color colorForPrice({
    required double price,
    required double refPrice,
    double ceilingPrice = 0,
    double floorPrice = 0,
    required Brightness brightness,
  }) {
    if (price <= 0 || refPrice <= 0) return reference(brightness);
    if (ceilingPrice > 0 && price >= ceilingPrice - 0.5) {
      return ceiling(brightness);
    }
    if (floorPrice > 0 && price <= floorPrice + 0.5) {
      return floor(brightness);
    }
    final diff = price - refPrice;
    if (diff.abs() < 0.001) return reference(brightness);
    return diff > 0 ? gain(brightness) : loss(brightness);
  }

  static Color colorForDelta(double delta, Brightness brightness) {
    if (delta.abs() < 0.001) return reference(brightness);
    return delta > 0 ? gain(brightness) : loss(brightness);
  }

  /// Standard Vietnam exchange daily price fluctuation bands.
  static double priceLimitPctForBoard(String? board) {
    switch ((board ?? '').trim().toUpperCase()) {
      case 'HNX':
        return 0.10;
      case 'UPCOM':
      case 'UPX':
        return 0.15;
      case 'HSX':
      case 'HOSE':
      default:
        return 0.07;
    }
  }

  static bool isWithinPriceLimit({
    required int priceVnd,
    required double refPrice,
    double ceilingPrice = 0,
    double floorPrice = 0,
    String? board,
  }) {
    if (priceVnd <= 0) return false;
    if (ceilingPrice > 0 && floorPrice > 0) {
      return priceVnd >= floorPrice.floor() && priceVnd <= ceilingPrice.ceil();
    }
    if (refPrice <= 0) return true;
    final pct = priceLimitPctForBoard(board);
    final lo = refPrice * (1 - pct) - 100;
    final hi = refPrice * (1 + pct) + 100;
    return priceVnd >= lo && priceVnd <= hi;
  }
}
