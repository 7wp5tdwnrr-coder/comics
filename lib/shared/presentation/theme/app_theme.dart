import 'package:flutter/cupertino.dart';

abstract final class AppTheme {
  static const coverCaption = Color(0xD12A231F);
  static const coverTitle = Color(0xFFFFFAF3);
  static const coverAuthor = Color(0xFFE9DCD0);
  static const paper = CupertinoDynamicColor.withBrightness(
    color: Color(0xFFFAF6EE),
    darkColor: Color(0xFF201C19),
  );
  static const ink = CupertinoDynamicColor.withBrightness(
    color: Color(0xFF29231F),
    darkColor: Color(0xFFF6EEE3),
  );
  static const vermilion = CupertinoDynamicColor.withBrightness(
    color: Color(0xFFAC3828),
    darkColor: Color(0xFFFF937A),
  );
  static const categorySurfaces = [
    CupertinoDynamicColor.withBrightness(
      color: Color(0xFFF0C5B6),
      darkColor: Color(0xFF56362E),
    ),
    CupertinoDynamicColor.withBrightness(
      color: Color(0xFFECD7AC),
      darkColor: Color(0xFF51432E),
    ),
    CupertinoDynamicColor.withBrightness(
      color: Color(0xFFE3D3C7),
      darkColor: Color(0xFF4C3D34),
    ),
  ];

  static CupertinoThemeData system() {
    return const CupertinoThemeData(
      primaryColor: vermilion,
      scaffoldBackgroundColor: paper,
      barBackgroundColor: paper,
      textTheme: CupertinoTextThemeData(
        primaryColor: vermilion,
        textStyle: TextStyle(
          fontFamily: '.SF Pro Text',
          fontSize: 17,
          color: ink,
        ),
      ),
    );
  }
}
