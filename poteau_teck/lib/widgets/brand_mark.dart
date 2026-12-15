import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme/app_colors.dart';
import '../providers/settings_provider.dart';

/// Logo de marque Poteau Teck : monogramme « PT » (P ivoire, T bois de teck
/// doré) avec une feuille de teck dans le creux du P, sur fond vert forêt.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 40, this.withShadow = true});

  final double size;
  final bool withShadow;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.3),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[Color(0xFF258556), Color(0xFF0E3E26)],
        ),
        boxShadow: withShadow
            ? <BoxShadow>[
                BoxShadow(
                  color: palette.primary.withOpacity(0.24),
                  blurRadius: size * 0.38,
                  offset: Offset(0, size * 0.12),
                ),
              ]
            : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: CustomPaint(
        size: Size.square(size),
        painter: const _BrandMarkPainter(),
      ),
    );
  }
}

class _BrandMarkPainter extends CustomPainter {
  const _BrandMarkPainter();

  // Emblème dessiné dans un repère 1024 puis centré (mêmes coordonnées que
  // tool/generate_icons.py pour des icônes identiques).
  static const double _designSize = 1024;
  static const double _bboxLeft = 236;
  static const double _bboxTop = 248;
  static const double _bboxWidth = 660;
  static const double _bboxHeight = 632;
  static const double _targetHeight = 600;
  static const double _scale = _targetHeight / _bboxHeight;
  static const double _offsetX =
      (_designSize - _bboxWidth * _scale) / 2 - _bboxLeft * _scale;
  static const double _offsetY =
      (_designSize - _targetHeight) / 2 - _bboxTop * _scale;

  static final Color _cream = const Color(0xFFF8F4EA);
  static final Color _goldTop = const Color(0xFFF4CC80);
  static final Color _goldBottom = const Color(0xFFD6943A);
  static final Color _leafTop = const Color(0xFFF9D894);
  static final Color _leafBottom = const Color(0xFFE1A64E);
  static final Color _vein = const Color(0xFF144F32);

  static final Path _pPath = _buildPPath();
  static final Path _tPath = _buildTPath();
  static final Path _leafPath = _buildLeafPath();
  static final Path _veinPath = _buildVeinPath();
  static final Path _silhouettePath = _buildSilhouettePath();

  static Path _buildPPath() {
    final Path stem = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTRB(236, 248, 324, 880),
          const Radius.circular(44),
        ),
      );
    final Path bowlRect = Path()
      ..addRect(const Rect.fromLTRB(280, 248, 408, 572));
    final Path bowlOval = Path()
      ..addOval(
        Rect.fromCircle(center: const Offset(408, 410), radius: 162),
      );
    final Path outer = Path.combine(
      PathOperation.union,
      Path.combine(PathOperation.union, stem, bowlRect),
      bowlOval,
    );

    final Path holeRect = Path()
      ..addRect(const Rect.fromLTRB(324, 336, 408, 484));
    final Path holeOval = Path()
      ..addOval(
        Rect.fromCircle(center: const Offset(408, 410), radius: 74),
      );
    final Path hole = Path.combine(
      PathOperation.union,
      holeRect,
      holeOval,
    );

    return Path.combine(PathOperation.difference, outer, hole);
  }

  static Path _buildTPath() {
    final Path bar = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTRB(612, 248, 896, 336),
          const Radius.circular(44),
        ),
      );
    final Path stem = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTRB(710, 248, 798, 880),
          const Radius.circular(44),
        ),
      );
    return Path.combine(PathOperation.union, bar, stem);
  }

  static Path _buildLeafPath() {
    return Path()
      ..moveTo(358, 410)
      ..cubicTo(384, 362, 422, 364, 452, 384)
      ..cubicTo(468, 422, 436, 452, 358, 410)
      ..close();
  }

  static Path _buildVeinPath() {
    return Path()
      ..moveTo(374, 410)
      ..cubicTo(394, 397, 414, 390, 438, 386);
  }

  static Path _buildSilhouettePath() {
    return Path()
      ..moveTo(596, 866)
      ..cubicTo(682, 704, 823, 664, 932, 686)
      ..cubicTo(904, 820, 772, 914, 596, 866)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final double unit = size.width / _designSize;

    // Silhouette de feuille très discrète en bas à droite.
    canvas.drawPath(
      _silhouettePath,
      Paint()
        ..color = Colors.white.withOpacity(0.05)
        ..style = PaintingStyle.fill,
    );

    canvas.save();
    canvas.scale(unit);
    canvas.translate(_offsetX, _offsetY);
    canvas.scale(_scale);

    // P ivoire.
    canvas.drawPath(
      _pPath,
      Paint()
        ..color = _cream
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );

    // T or teck avec dégradé vertical.
    final Rect tBounds = const Rect.fromLTRB(612, 248, 896, 880);
    canvas.drawPath(
      _tPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[_goldTop, _goldBottom],
        ).createShader(tBounds)
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );

    // Feuille de teck dans le creux du P.
    final Rect leafBounds = const Rect.fromLTRB(358, 360, 452, 452);
    canvas.drawPath(
      _leafPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[_leafTop, _leafBottom],
        ).createShader(leafBounds)
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
    canvas.drawPath(
      _veinPath,
      Paint()
        ..color = _vein
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round
        ..isAntiAlias = true,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BrandMarkPainter oldDelegate) => false;
}

/// Logo de l'entreprise s'il existe, sinon le logo Poteau Teck.
class CompanyLogo extends ConsumerWidget {
  const CompanyLogo({super.key, this.size = 40, this.withShadow = true});

  final double size;
  final bool withShadow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    if (!settings.hasLogo) {
      return BrandMark(size: size, withShadow: withShadow);
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.3),
        border: Border.all(color: context.palette.line),
        color: Colors.white,
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.memory(
        settings.logoBytes!,
        fit: BoxFit.contain,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => BrandMark(size: size, withShadow: false),
      ),
    );
  }
}
