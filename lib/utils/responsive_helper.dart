import 'package:flutter/material.dart';

/// Responsive Design Helper
/// Provides adaptive dimensions and text styles for all screen sizes
class ResponsiveHelper {
  static late MediaQueryData _mediaQuery;
  static late Size _screenSize;

  /// Initialize the responsive helper with context
  static void init(BuildContext context) {
    _mediaQuery = MediaQuery.of(context);
    _screenSize = _mediaQuery.size;
  }

  /// Get screen width
  static double get screenWidth => _screenSize.width;

  /// Get screen height
  static double get screenHeight => _screenSize.height;

  /// Get device orientation
  static Orientation get orientation => _mediaQuery.orientation;

  /// Check if device is in portrait mode
  static bool get isPortrait => orientation == Orientation.portrait;

  /// Check if device is in landscape mode
  static bool get isLandscape => orientation == Orientation.landscape;

  /// Check if device is a tablet (width > 600)
  static bool get isTablet => screenWidth > 600;

  /// Check if device is a small phone (width < 360)
  static bool get isSmallPhone => screenWidth < 360;

  /// Responsive width - scales with screen width
  static double responsiveWidth(double baseWidth) {
    if (screenWidth >= 600) {
      // Tablet/large screen - cap at 600 width portion
      return baseWidth * (600 / 450);
    }
    return baseWidth * (screenWidth / 450);
  }

  /// Responsive height - scales with screen height
  static double responsiveHeight(double baseHeight) {
    return baseHeight * (screenHeight / 900);
  }

  /// Responsive padding - scales with screen size
  static double responsivePadding(double basePadding) {
    return basePadding * (screenWidth / 450);
  }

  /// Responsive font size - scales intelligently
  static double responsiveFontSize(double baseFontSize) {
    double scaledSize = baseFontSize * (screenWidth / 450);
    
    // Limit maximum scale to avoid huge text on large screens
    if (scaledSize > baseFontSize * 1.5) {
      return baseFontSize * 1.5;
    }
    // Limit minimum scale
    if (scaledSize < baseFontSize * 0.8) {
      return baseFontSize * 0.8;
    }
    return scaledSize;
  }

  /// Get responsive text style
  static TextStyle responsiveTextStyle({
    required double fontSize,
    Color color = Colors.white,
    FontWeight fontWeight = FontWeight.normal,
    String fontFamily = 'Inter',
  }) {
    return TextStyle(
      fontSize: responsiveFontSize(fontSize),
      color: color,
      fontWeight: fontWeight,
      fontFamily: fontFamily,
    );
  }

  /// Get responsive AppBar title style
  static TextStyle get appBarTitleStyle => responsiveTextStyle(
    fontSize: 20,
    fontWeight: FontWeight.bold,
    color: Colors.white,
  );

  /// Get responsive heading style
  static TextStyle get headingStyle => responsiveTextStyle(
    fontSize: 32,
    fontFamily: 'Jolly Lodger',
    fontWeight: FontWeight.w400,
    color: Colors.white,
  );

  /// Get responsive subheading style
  static TextStyle get subheadingStyle => responsiveTextStyle(
    fontSize: 24,
    fontFamily: 'Jolly Lodger',
    fontWeight: FontWeight.w400,
    color: Colors.white,
  );

  /// Get responsive button height
  static double get responsiveButtonHeight {
    if (isTablet) return 56;
    if (isSmallPhone) return 48;
    return 60;
  }

  /// Get responsive corner radius
  static double get responsiveRadius {
    if (isTablet) return 20;
    return 15;
  }

  /// Get responsive padding for screens
  static double get responsiveScreenPadding {
    if (isTablet) return 40;
    if (isSmallPhone) return 16;
    return 30;
  }

  /// Get responsive icon size
  static double responsiveIconSize(double baseSize) {
    return responsiveFontSize(baseSize);
  }

  /// Get responsive SizedBox height
  static double responsiveSpacing({required SpacingType type}) {
    switch (type) {
      case SpacingType.xs:
        return responsivePadding(4);
      case SpacingType.sm:
        return responsivePadding(8);
      case SpacingType.md:
        return responsivePadding(16);
      case SpacingType.lg:
        return responsivePadding(24);
      case SpacingType.xl:
        return responsivePadding(32);
      case SpacingType.xxl:
        return responsivePadding(48);
    }
  }
}

enum SpacingType { xs, sm, md, lg, xl, xxl }

/// Extension for easier responsive access
extension ResponsiveContext on BuildContext {
  double get screenWidth => MediaQuery.of(this).size.width;
  double get screenHeight => MediaQuery.of(this).size.height;
  bool get isTablet => screenWidth > 600;
  bool get isPortrait => MediaQuery.of(this).orientation == Orientation.portrait;
  
  double responsiveWidth(double baseWidth) {
    return baseWidth * (screenWidth / 450);
  }

  double responsiveHeight(double baseHeight) {
    return baseHeight * (screenHeight / 900);
  }

  double responsiveFontSize(double baseFontSize) {
    double scaledSize = baseFontSize * (screenWidth / 450);
    if (scaledSize > baseFontSize * 1.5) return baseFontSize * 1.5;
    if (scaledSize < baseFontSize * 0.8) return baseFontSize * 0.8;
    return scaledSize;
  }
}
