import 'dart:io';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Tüm ekranların arkasında tek noktadan gösterilen yerel arkaplan.
class AppBackground extends StatefulWidget {
  const AppBackground({super.key, required this.child});

  final Widget child;

  static final ValueNotifier<String?> path = ValueNotifier<String?>(null);

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    path.value = prefs.getString('background_image_path');
  }

  static Future<void> setPath(String? value) async {
    final prefs = await SharedPreferences.getInstance();
    if (value == null) {
      await prefs.remove('background_image_path');
    } else {
      await prefs.setString('background_image_path', value);
    }
    path.value = value;
  }

  @override
  State<AppBackground> createState() => _AppBackgroundState();
}

class _AppBackgroundState extends State<AppBackground> {
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String?>(
      valueListenable: AppBackground.path,
      builder: (context, backgroundPath, _) {
        return Stack(
          children: [
            const Positioned.fill(child: ColoredBox(color: Color(0xFF0D1117))),
            if (backgroundPath != null && backgroundPath.isNotEmpty)
              Positioned.fill(
                child: Image.file(
                  File(backgroundPath),
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) =>
                      const SizedBox.shrink(),
                ),
              ),
            const Positioned.fill(
              child: Opacity(opacity: 0.25, child: ColoredBox(color: Colors.black54)),
            ),
            widget.child,
          ],
        );
      },
    );
  }
}
