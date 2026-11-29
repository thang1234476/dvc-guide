import 'package:flutter/material.dart';

/// Application color palette (Vietnamese warm red, cream pink & gold theme).
/// All colors are defined here to maintain consistency across the app.
class AppColors {
  AppColors._(); // Prevent instantiation

  // ── Brand Colors (Vietnamese lively red & header gradient) ──────────────────
  static const Color primary = Color(0xFFD32A1E);       // Brighter, lively Vietnamese Red
  static const Color primaryLight = Color(0xFFEF6A5E);  // Soft Red (Dark mode primary)
  static const Color primaryDark = Color(0xFFA3180F);   // Deep Red / Error
  static const Color primaryContainer = Color(0xFFFBDAD5);
  static const Color onPrimaryContainer = Color(0xFF8A1810);

  // Header Red Gradients
  static const Color headerGradientStart = Color(0xFFC4141C); // Top-left
  static const Color headerGradientEnd = Color(0xFFDC2C20);   // Bottom-right
  static const Color headerGradientDarkStart = Color(0xFF5A1A16);
  static const Color headerGradientDarkEnd = Color(0xFF7A241D);

  static const Color secondary = Color(0xFFE8A33D);     // Soft Flag Gold
  static const Color secondaryLight = Color(0xFFF3C06D);
  static const Color secondaryDark = Color(0xFFB7791F);
  static const Color secondaryContainer = Color(0xFFFCEFD6); // Soft Gold Container
  static const Color onSecondaryContainer = Color(0xFF6B4A0F);

  // ── Background & Pattern Colors ─────────────────────────────────────────────
  // Light: Vàng kem nhạt (#FFFDF7 / #FFFAEC) có gradient rất nhẹ từ #FFFAEC xuống #FDF3DC
  static const Color scaffoldBackgroundLight = Color(0xFFFFFAEC);
  static const Color scaffoldGradientTop = Color(0xFFFFFAEC);
  static const Color scaffoldGradientBottom = Color(0xFFFDF3DC);
  static const Color scaffoldBackgroundDark = Color(0xFF1E1716);  // Tối ấm

  // Drum pattern on background (màu #EFDDB5, nhạt và ở vùng trống)
  static const Color drumPatternLight = Color(0xFFEFDDB5);        // Hoa văn vàng kem rất nhạt
  static const Color drumPatternStrongLight = Color(0xFFE6CC96);  // Màn auth (#E6CC96 đậm hơn)
  static const Color drumPatternSubtleLight = Color(0xFFF7ECDA);  // Hoa văn subtle
  static const Color drumPatternDark = Color(0xFF3A2825);
  static const Color drumPatternStrongDark = Color(0xFF4A322E);
  static const Color drumPatternSubtleDark = Color(0xFF2B1F1D);

  // ── Navigation Bar Colors ────────────────────────────────────────────────────
  static const Color navBarBackgroundLight = Color(0xFFFFFDF7);
  static const Color navBarBackgroundDark = Color(0xFF2A201E);
  static const Color navBarUnselected = Color(0xFF6B5A3A);
  static const Color navBarSelected = Color(0xFFA3180F);

  // ── Banner "Dữ liệu mẫu" Gradient & Border ──────────────────────────────────
  static const Color bannerGradientStart = Color(0xFFFCEBBE);
  static const Color bannerGradientEnd = Color(0xFFF8DE9A);
  static const Color bannerBorder = Color(0xFFEFCB74);
  static const Color bannerText = Color(0xFF5E4410);

  // ── Secondary Action / Gold Buttons & Badges ─────────────────────────────────
  static const Color goldBorder = Color(0xFFE8A33D);
  static const Color goldText = Color(0xFF6B4A0F);
  static const Color goldTextDark = Color(0xFFF3D9A0);
  static const Color goldChipBackground = Color(0xFFFFF8E6);
  static const Color goldChipBackgroundDark = Color(0xFF2A201E);
  static const Color infoBannerBackground = Color(0xFFFFFDF7);

  // ── Surface Colors (Card, Ô nhập, Dialog #FFFDF7, viền 1px #F0E4CC) ──────────
  static const Color surface = Color(0xFFFFFDF7);       // Trắng kem #FFFDF7
  static const Color surfaceDark = Color(0xFF2A201E);
  static const Color cardLight = Color(0xFFFFFDF7);     // Card #FFFDF7
  static const Color cardDark = Color(0xFF2A201E);
  static const Color cardBorder = Color(0xFFF0E4CC);    // Viền 1px #F0E4CC
  static const Color cardShadow = Color(0x126B4A0F);    // Bóng nâu vàng: #6B4A0F alpha 0.07 (~0x12)
  static const Color surfaceVariant = Color(0xFFF0E4CC);
  static const Color surfaceVariantDark = Color(0xFF3D2E2B);
  static const Color outline = Color(0xFFF0E4CC);
  static const Color outlineBorderWarm = Color(0xFFE0CEBA);
  static const Color outlineDark = Color(0xFF5C4743);

  // ── Category Tag / Nhãn danh mục trong card ─────────────────────────────────
  // Nhãn danh mục (Hộ tịch, Xuất nhập cảnh...) & ô nhãn trung tính: nền #F6ECD3, chữ/icon #6B5A3A
  static const Color categoryTagBackground = Color(0xFFF6ECD3);
  static const Color categoryTagText = Color(0xFF6B5A3A);

  // ── Text Colors ─────────────────────────────────────────────────────────────
  static const Color textPrimary = Color(0xFF4A1D1A);   // Nâu đỏ đậm #4A1D1A
  static const Color textSecondary = Color(0xFF6F6253); // Chữ phụ #6F6253
  static const Color maThuTuc = Color(0xFFD0021B);       // Mã thủ tục #D0021B
  static const Color textHint = Color(0xFF9D8A86);
  static const Color textPrimaryDark = Color(0xFFF5EBE9);
  static const Color textSecondaryDark = Color(0xFFD5C2BE);

  // ── Status Colors ────────────────────────────────────────────────────────────
  // Success (dịu mắt)
  static const Color success = Color(0xFF2E6B3A);
  static const Color successContainer = Color(0xFFE4F1E6);
  static const Color onSuccessContainer = Color(0xFF2E6B3A);

  // Warning (vàng dịu)
  static const Color warning = Color(0xFFB7791F);
  static const Color warningContainer = Color(0xFFFCEFD6);
  static const Color onWarningContainer = Color(0xFF6B4A0F);

  // Info (tông trung tính ấm, không dùng xanh dương)
  static const Color info = Color(0xFF6F6253);
  static const Color infoContainer = Color(0xFFF6ECD3);
  static const Color onInfoContainer = Color(0xFF4A1D1A);

  // Error & Danger zone (đỏ đậm hơn chủ đạo)
  static const Color error = Color(0xFFA3180F);
  static const Color errorContainer = Color(0xFFFCE3DF);
  static const Color onErrorContainer = Color(0xFFA3180F);

  // ── Neutral ─────────────────────────────────────────────────────────────────
  static const Color divider = Color(0xFFF0E4CC);
  static const Color dividerDark = Color(0xFF3D2E2B);
}
