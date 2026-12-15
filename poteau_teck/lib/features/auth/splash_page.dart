import 'package:flutter/material.dart';

import '../../widgets/brand_mark.dart';

/// Écran affiché pendant la vérification de la session enregistrée.
class SplashPage extends StatelessWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: BrandMark(size: 78, withShadow: false),
      ),
    );
  }
}
