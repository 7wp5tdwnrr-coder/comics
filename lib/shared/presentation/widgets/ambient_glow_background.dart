import 'package:comics/shared/presentation/theme/app_theme.dart';
import 'package:flutter/cupertino.dart';

class AmbientGlowBackground extends StatelessWidget {
  const AmbientGlowBackground({super.key});

  @override
  Widget build(BuildContext context) {
    return ColoredBox(color: AppTheme.paper.resolveFrom(context));
  }
}
