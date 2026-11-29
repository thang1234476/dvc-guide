import 'package:flutter/material.dart';

/// Renders the real Dong Son drum PNG watermark (`assets/images/trong_dong_header.png`)
/// positioned at the top-right of red headers/AppBars, cut by the top and right edges,
/// with a horizontal gradient fade to the left so header text remains crisp and unobstructed.
class HeaderPattern extends StatefulWidget {
  final bool isDark;

  const HeaderPattern({
    super.key,
    this.isDark = false,
  });

  @override
  State<HeaderPattern> createState() => _HeaderPatternState();
}

class _HeaderPatternState extends State<HeaderPattern> {
  static const String _assetPath = 'assets/images/trong_dong_header.png';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Precache the asset for instant rendering
    precacheImage(const AssetImage(_assetPath), context);
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    // Diameter ≈ 95% of screen width
    final diameter = screenWidth * 0.95;

    // Color tint and opacity per spec:
    // Light: vàng đồng #E9A23B, opacity 0.55
    // Dark: #F0B070, opacity 0.30
    final Color tintColor = widget.isDark
        ? const Color(0xFFF0B070)
        : const Color(0xFFE9A23B);
    final double opacity = widget.isDark ? 0.30 : 0.55;

    return IgnorePointer(
      child: RepaintBoundary(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final headerHeight = constraints.maxHeight;

            // Center placement: x ≈ 88% screen width, y ≈ 12% header height
            final centerX = screenWidth * 0.88;
            final centerY = headerHeight * 0.12;

            final left = centerX - (diameter / 2);
            final top = centerY - (diameter / 2);

            return ClipRect(
              child: ShaderMask(
                // Fade from transparent on the left (~55% width) to opaque on the right
                shaderCallback: (bounds) {
                  return const LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      Colors.transparent,
                      Colors.transparent,
                      Colors.white,
                    ],
                    stops: [0.0, 0.45, 1.0],
                  ).createShader(bounds);
                },
                blendMode: BlendMode.dstIn,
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
                          color: tintColor,
                          colorBlendMode: BlendMode.srcIn,
                          fit: BoxFit.contain,
                          filterQuality: FilterQuality.medium,
                          gaplessPlayback: true,
                          cacheWidth: 1024,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
