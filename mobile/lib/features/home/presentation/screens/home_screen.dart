import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import 'home_mobile_screen.dart';
import 'home_web_screen.dart';

/// Bộ chọn giao diện trang chủ: web dùng bố cục rộng, điện thoại giữ nguyên bản cũ.
/// Router vẫn gọi HomeScreen(initialQuery: ...) như trước nên không phải sửa gì.
class HomeScreen extends StatelessWidget {
  final String? initialQuery;

  const HomeScreen({super.key, this.initialQuery});

  @override
  Widget build(BuildContext context) {
    return kIsWeb
        ? HomeWebScreen(initialQuery: initialQuery)
        : HomeMobileScreen(initialQuery: initialQuery);
  }
}