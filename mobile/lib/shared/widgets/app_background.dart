import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../app/theme/app_colors.dart';

enum AppBackgroundIntensity {
  strong, // Splash, Onboarding, Login, Register
  normal, // Home, Settings, My Cases list
  subtle, // Chat, Procedure Detail, Case Check
}

/// A Vietnamese Dong Son drum background widget powered by real PNG assets
/// (`assets/images/trong_dong_nen.png`).
/// Maintains the warm yellow-cream gradient (#FFFAEC -> #FDF3DC) underneath,
/// and precaches images for instant rendering.
class AppBackground extends StatefulWidget {
  final Widget child;
  final AppBackgroundIntensity intensity;

  const AppBackground({
    super.key,
    required this.child,
    this.intensity = AppBackgroundIntensity.normal,
  });

  @override
  State<AppBackground> createState() => _AppBackgroundState();
}

class _AppBackgroundState extends State<AppBackground> {
  static const String _assetPath = 'assets/images/trong_dong_nen.png';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    precacheImage(const AssetImage(_assetPath), context);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final overlayStyle = SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // 1. Subtle warm background gradient (#FFFAEC top -> #FDF3DC bottom in Light)
          Container(
            decoration: BoxDecoration(
              gradient: isDark
                  ? null
                  : const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        AppColors.scaffoldGradientTop,
                        AppColors.scaffoldGradientBottom,
                      ],
                    ),
              color: isDark ? AppColors.scaffoldBackgroundDark : null,
            ),
          ),

          // 2. Dong Son drum PNG pattern background
          IgnorePointer(
            child: RepaintBoundary(
              child: _DrumBackgroundPattern(
                intensity: widget.intensity,
                isDark: isDark,
              ),
            ),
          ),

          // 3. Child content
          widget.child,
        ],
      ),
    );
  }
}

class _DrumBackgroundPattern extends StatelessWidget {
  final AppBackgroundIntensity intensity;
  final bool isDark;

  const _DrumBackgroundPattern({
    required this.intensity,
    required this.isDark,
  });

  static const String _assetPath = 'assets/images/trong_dong_nen.png';

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final screenWidth = mediaQuery.size.width;
    final screenHeight = mediaQuery.size.height;

    // Parameters per spec:
    // Mức thường và subtle:
    //   - Đường kính: 65% width (thu nhỏ 1/2 từ 130%), tâm x ≈ 12% width, y ≈ 90% height
    //   - Thấy khoảng 55-60% mặt trống ở góc dưới trái, cắt nhẹ bởi mép dưới và mép trái
    //   - Opacity: thường = 0.70 (Light), subtle = 0.45 (Light)
    // Mức strong (Splash, Onboarding, Đăng nhập, Đăng ký):
    //   - Mặt chính: đường kính 75% width (thu nhỏ 1/2 từ 150%), tâm x ≈ 80% width, y ≈ 24% height
    //     Opacity: 0.85 (Light)
    //   - Mặt phụ: đường kính 45% width (thu nhỏ 1/2 từ 90%), tâm x ≈ 10% width, y ≈ 92% height
    //     Opacity: 0.50 (Light)
    // Dark theme:
    //   - Màu tô #5A3A33, opacity nhân 0.70

    final Color tintColor;
    if (isDark) {
      tintColor = const Color(0xFF5A3A33);
    } else {
      tintColor = (intensity == AppBackgroundIntensity.strong)
          ? const Color(0xFFDDBE7A)
          : const Color(0xFFE8D091);
    }

    final double darkMultiplier = isDark ? 0.70 : 1.0;

    if (intensity == AppBackgroundIntensity.strong) {
      final primaryDiameter = screenWidth * 0.75;
      final primaryLeft = (screenWidth * 0.80) - (primaryDiameter / 2);
      final primaryTop = (screenHeight * 0.24) - (primaryDiameter / 2);
      final primaryOpacity = (0.85 * darkMultiplier).clamp(0.0, 1.0);

      final secondaryDiameter = screenWidth * 0.45;
      final secondaryLeft = (screenWidth * 0.10) - (secondaryDiameter / 2);
      final secondaryTop = (screenHeight * 0.92) - (secondaryDiameter / 2);
      final secondaryOpacity = (0.50 * darkMultiplier).clamp(0.0, 1.0);

      return ClipRect(
        child: Stack(
          children: [
            // Primary drum in top-right
            Positioned(
              left: primaryLeft,
              top: primaryTop,
              width: primaryDiameter,
              height: primaryDiameter,
              child: Opacity(
                opacity: primaryOpacity,
                child: Image.asset(
                  _assetPath,
                  width: primaryDiameter,
                  height: primaryDiameter,
                  color: tintColor,
                  colorBlendMode: BlendMode.srcIn,
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.high,
                  gaplessPlayback: true,
                ),
              ),
            ),
            // Secondary drum in bottom-left
            Positioned(
              left: secondaryLeft,
              top: secondaryTop,
              width: secondaryDiameter,
              height: secondaryDiameter,
              child: Opacity(
                opacity: secondaryOpacity,
                child: Image.asset(
                  _assetPath,
                  width: secondaryDiameter,
                  height: secondaryDiameter,
                  color: tintColor,
                  colorBlendMode: BlendMode.srcIn,
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.high,
                  gaplessPlayback: true,
                ),
              ),
            ),
          ],
        ),
      );
    } else {
      final diameter = screenWidth * 0.65;
      final left = (screenWidth * 0.12) - (diameter / 2);
      final top = (screenHeight * 0.90) - (diameter / 2);

      final double baseOpacity = (intensity == AppBackgroundIntensity.subtle) ? 0.45 : 0.70;
      final opacity = (baseOpacity * darkMultiplier).clamp(0.0, 1.0);

      return ClipRect(
        child: Stack(
          children: [
            Positioned(
              left: left,
              top: top,
              width: diameter,
              height: diameter,
              child: Opacity(
                opacity: opacity,
                child: Image.asset(
                  _assetPath,
                  width: diameter,
                  height: diameter,
                  color: tintColor,
                  colorBlendMode: BlendMode.srcIn,
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.high,
                  gaplessPlayback: true,
                ),
              ),
            ),
          ],
        ),
      );
    }
  }
}
