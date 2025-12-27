import 'package:flutter/material.dart';

// Точки переключения макета (брейкпоинты)
const int mobileBreakpoint = 600; 
const int tabletBreakpoint = 900; 

class ResponsiveLayout extends StatelessWidget {
  final Widget mobile;
  final Widget tablet;
  final Widget desktop;

  const ResponsiveLayout({
    super.key,
    required this.mobile,
    required this.tablet,
    required this.desktop,
  });

  // Вспомогательный метод для определения, является ли текущий экран мобильным
  static bool isMobile(BuildContext context) =>
      MediaQuery.of(context).size.width < mobileBreakpoint;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= tabletBreakpoint) {
          // Широкие экраны (Desktop)
          return desktop;
        } else if (constraints.maxWidth >= mobileBreakpoint) {
          // Средние экраны (Tablet)
          return tablet;
        } else {
          // Узкие экраны (Mobile)
          return mobile;
        }
      },
    );
  }
}