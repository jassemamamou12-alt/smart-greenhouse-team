import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Mini-courbe (sparkline) d'un historique de mesures.
///
/// L'animation est bornee (une seule fois, 0 -> 1) pour rester
/// fluide et compatible avec les tests `pumpAndSettle`.
class Sparkline extends StatelessWidget {
  const Sparkline({
    super.key,
    required this.valeurs,
    required this.couleur,
    this.hauteur = 44,
    this.avecRemplissage = true,
  });

  final List<double> valeurs;
  final Color couleur;
  final double hauteur;
  final bool avecRemplissage;

  @override
  Widget build(BuildContext context) {
    if (valeurs.length < 2) {
      return SizedBox(height: hauteur, width: double.infinity);
    }
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 650),
      curve: Curves.easeOutCubic,
      builder: (BuildContext context, double progression, Widget? child) {
        return CustomPaint(
          size: Size(double.infinity, hauteur),
          painter: _SparklinePainter(
            valeurs: valeurs,
            couleur: couleur,
            progression: progression,
            remplissage: avecRemplissage,
          ),
        );
      },
    );
  }
}

class _SparklinePainter extends CustomPainter {
  const _SparklinePainter({
    required this.valeurs,
    required this.couleur,
    required this.progression,
    required this.remplissage,
  });

  final List<double> valeurs;
  final Color couleur;
  final double progression;
  final bool remplissage;

  @override
  void paint(Canvas canvas, Size size) {
    if (valeurs.length < 2) return;

    final double min = valeurs.reduce(math.min);
    final double max = valeurs.reduce(math.max);
    final double amplitude = (max - min).abs() < 0.0001 ? 1 : (max - min);

    const double marge = 5;
    final double hauteurUtile = size.height - marge * 2;

    Offset pointAt(int i) {
      final double x = size.width * i / (valeurs.length - 1);
      final double ratio = (valeurs[i] - min) / amplitude;
      final double y = marge + hauteurUtile * (1 - ratio);
      return Offset(x, y);
    }

    final Path ligne = Path()..moveTo(pointAt(0).dx, pointAt(0).dy);
    for (int i = 1; i < valeurs.length; i++) {
      final Offset precedent = pointAt(i - 1);
      final Offset actuel = pointAt(i);
      final Offset centre = Offset(
        (precedent.dx + actuel.dx) / 2,
        (precedent.dy + actuel.dy) / 2,
      );
      ligne.quadraticBezierTo(
        precedent.dx,
        precedent.dy,
        centre.dx,
        centre.dy,
      );
      ligne.quadraticBezierTo(actuel.dx, actuel.dy, actuel.dx, actuel.dy);
    }

    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, size.width * progression, size.height));

    if (remplissage) {
      final Path aire = Path.from(ligne)
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close();
      canvas.drawPath(
        aire,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              couleur.withAlpha(72),
              couleur.withAlpha(4),
            ],
          ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
      );
    }

    canvas.drawPath(
      ligne,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = couleur,
    );

    final Offset derniere = pointAt(valeurs.length - 1);
    canvas.drawCircle(derniere, 4.5, Paint()..color = Colors.white);
    canvas.drawCircle(derniere, 3.2, Paint()..color = couleur);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SparklinePainter ancien) =>
      ancien.progression != progression ||
      ancien.valeurs != valeurs ||
      ancien.couleur != couleur;
}

/// Graphique de tendance complet avec bande de seuil normale,
/// quadrillage leger, points selectionnables et info-bulle.
class GraphiqueCourbe extends StatefulWidget {
  const GraphiqueCourbe({
    super.key,
    required this.valeurs,
    required this.etiquettes,
    required this.unite,
    required this.couleur,
    this.seuilMin,
    this.seuilMax,
    this.hauteur = 190,
  });

  final List<double> valeurs;
  final List<String> etiquettes;
  final String unite;
  final Color couleur;
  final double? seuilMin;
  final double? seuilMax;
  final double hauteur;

  @override
  State<GraphiqueCourbe> createState() => _GraphiqueCourbeState();
}

class _GraphiqueCourbeState extends State<GraphiqueCourbe> {
  int? _indexSelectionne;

  void _selectionnerDepuisPosition(double dx, double largeur) {
    if (widget.valeurs.length < 2 || largeur <= 0) return;
    const double padG = 36;
    const double padD = 12;
    final double utile = math.max(1, largeur - padG - padD);
    final double ratio = ((dx - padG) / utile).clamp(0.0, 1.0);
    final int idx = (ratio * (widget.valeurs.length - 1)).round();
    if (_indexSelectionne != idx) {
      setState(() => _indexSelectionne = idx);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.valeurs.length < 2) {
      return SizedBox(height: widget.hauteur);
    }

    final int idx = _indexSelectionne ?? (widget.valeurs.length - 1);
    final double valActive = widget.valeurs[idx];
    final String heureActive =
        idx < widget.etiquettes.length ? widget.etiquettes[idx] : '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: widget.couleur.withAlpha(22),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '${valActive.toStringAsFixed(1)} ${widget.unite}',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: widget.couleur,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              _indexSelectionne == null
                  ? 'Dernier point · $heureActive'
                  : 'Relevé à $heureActive',
              style: const TextStyle(
                fontSize: 12.5,
                color: Palette.brume,
                fontWeight: FontWeight.w600,
              ),
            ),
            const Spacer(),
            if (_indexSelectionne != null)
              GestureDetector(
                onTap: () => setState(() => _indexSelectionne = null),
                child: const Text(
                  'Réinitialiser',
                  style: TextStyle(
                    fontSize: 12,
                    color: Palette.vert,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (TapDownDetails d) =>
                  _selectionnerDepuisPosition(d.localPosition.dx, constraints.maxWidth),
              onHorizontalDragUpdate: (DragUpdateDetails d) =>
                  _selectionnerDepuisPosition(d.localPosition.dx, constraints.maxWidth),
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: 1),
                duration: const Duration(milliseconds: 750),
                curve: Curves.easeOutCubic,
                builder: (BuildContext context, double prog, Widget? child) {
                  return CustomPaint(
                    size: Size(constraints.maxWidth, widget.hauteur),
                    painter: _GraphiqueCourbePainter(
                      valeurs: widget.valeurs,
                      etiquettes: widget.etiquettes,
                      couleur: widget.couleur,
                      seuilMin: widget.seuilMin,
                      seuilMax: widget.seuilMax,
                      indexSelectionne: idx,
                      progression: prog,
                    ),
                  );
                },
              ),
            );
          },
        ),
      ],
    );
  }
}

class _GraphiqueCourbePainter extends CustomPainter {
  const _GraphiqueCourbePainter({
    required this.valeurs,
    required this.etiquettes,
    required this.couleur,
    required this.seuilMin,
    required this.seuilMax,
    required this.indexSelectionne,
    required this.progression,
  });

  final List<double> valeurs;
  final List<String> etiquettes;
  final Color couleur;
  final double? seuilMin;
  final double? seuilMax;
  final int indexSelectionne;
  final double progression;

  @override
  void paint(Canvas canvas, Size size) {
    const double padG = 36;
    const double padD = 12;
    const double padH = 12;
    const double padB = 26;

    final double largeur = size.width - padG - padD;
    final double hauteur = size.height - padH - padB;
    if (largeur <= 0 || hauteur <= 0) return;

    double minVal = valeurs.reduce(math.min);
    double maxVal = valeurs.reduce(math.max);
    if (seuilMin != null) minVal = math.min(minVal, seuilMin!);
    if (seuilMax != null) maxVal = math.max(maxVal, seuilMax!);
    final double margeVal = math.max(2.0, (maxVal - minVal) * 0.12);
    minVal -= margeVal;
    maxVal += margeVal;
    final double amplitude = (maxVal - minVal).abs() < 0.0001 ? 1 : (maxVal - minVal);

    double yPour(double v) {
      final double r = (v - minVal) / amplitude;
      return padH + hauteur * (1 - r);
    }

    Offset pointAt(int i) {
      final double x = padG + largeur * i / (valeurs.length - 1);
      return Offset(x, yPour(valeurs[i]));
    }

    // Bande de plage normale si disponible.
    if (seuilMin != null && seuilMax != null) {
      final double yTop = yPour(seuilMax!).clamp(padH, padH + hauteur);
      final double yBot = yPour(seuilMin!).clamp(padH, padH + hauteur);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(padG, yTop, padG + largeur, yBot),
          const Radius.circular(8),
        ),
        Paint()..color = Palette.vert.withAlpha(18),
      );
    }

    // Quadrillage horizontal (3 lignes) + labels Y.
    final TextPainter tp = TextPainter(textDirection: TextDirection.ltr);
    for (int k = 0; k <= 2; k++) {
      final double frac = k / 2;
      final double y = padH + hauteur * frac;
      final double v = maxVal - (maxVal - minVal) * frac;
      canvas.drawLine(
        Offset(padG, y),
        Offset(padG + largeur, y),
        Paint()
          ..color = Palette.encre.withAlpha(14)
          ..strokeWidth = 1,
      );
      tp.text = TextSpan(
        text: v.toStringAsFixed(0),
        style: const TextStyle(
          fontSize: 10.5,
          color: Palette.brume,
          fontWeight: FontWeight.w600,
        ),
      );
      tp.layout();
      tp.paint(canvas, Offset(0, y - tp.height / 2));
    }

    // Courbe lissee.
    final Path ligne = Path()..moveTo(pointAt(0).dx, pointAt(0).dy);
    for (int i = 1; i < valeurs.length; i++) {
      final Offset p0 = pointAt(i - 1);
      final Offset p1 = pointAt(i);
      final Offset mid = Offset((p0.dx + p1.dx) / 2, (p0.dy + p1.dy) / 2);
      ligne.quadraticBezierTo(p0.dx, p0.dy, mid.dx, mid.dy);
      ligne.quadraticBezierTo(p1.dx, p1.dy, p1.dx, p1.dy);
    }

    canvas.save();
    canvas.clipRect(
      Rect.fromLTWH(padG - 6, 0, (largeur + 12) * progression, size.height),
    );

    final Path aire = Path.from(ligne)
      ..lineTo(padG + largeur, padH + hauteur)
      ..lineTo(padG, padH + hauteur)
      ..close();

    canvas.drawPath(
      aire,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            couleur.withAlpha(80),
            couleur.withAlpha(4),
          ],
        ).createShader(Rect.fromLTWH(padG, padH, largeur, hauteur)),
    );

    canvas.drawPath(
      ligne,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = couleur,
    );

    // Points discrets.
    for (int i = 0; i < valeurs.length; i++) {
      final Offset pt = pointAt(i);
      final bool actif = i == indexSelectionne;
      if (actif) {
        canvas.drawLine(
          Offset(pt.dx, padH),
          Offset(pt.dx, padH + hauteur),
          Paint()
            ..color = couleur.withAlpha(75)
            ..strokeWidth = 1.4,
        );
        canvas.drawCircle(pt, 7.5, Paint()..color = couleur.withAlpha(45));
        canvas.drawCircle(pt, 5, Paint()..color = Colors.white);
        canvas.drawCircle(pt, 3.5, Paint()..color = couleur);
      } else {
        canvas.drawCircle(pt, 2.5, Paint()..color = couleur.withAlpha(140));
      }
    }
    canvas.restore();

    // Etiquettes X (debut, milieu, fin).
    if (etiquettes.length == valeurs.length) {
      final List<int> indices = <int>{
        0,
        valeurs.length ~/ 2,
        valeurs.length - 1,
      }.toList();
      for (final int i in indices) {
        final double x = pointAt(i).dx;
        tp.text = TextSpan(
          text: etiquettes[i],
          style: TextStyle(
            fontSize: 10.5,
            color: i == indexSelectionne ? Palette.encre : Palette.brume,
            fontWeight:
                i == indexSelectionne ? FontWeight.w800 : FontWeight.w600,
          ),
        );
        tp.layout();
        final double clampedX =
            (x - tp.width / 2).clamp(padG, padG + largeur - tp.width);
        tp.paint(canvas, Offset(clampedX, padH + hauteur + 8));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _GraphiqueCourbePainter ancien) =>
      ancien.progression != progression ||
      ancien.indexSelectionne != indexSelectionne ||
      ancien.valeurs != valeurs ||
      ancien.couleur != couleur;
}

/// Jauge circulaire : positionne la valeur courante dans sa plage normale.
class JaugeSeuil extends StatelessWidget {
  const JaugeSeuil({
    super.key,
    required this.valeur,
    required this.min,
    required this.max,
    required this.couleur,
    required this.enfant,
    this.taille = 216,
  });

  final double valeur;
  final double min;
  final double max;
  final Color couleur;
  final Widget enfant;
  final double taille;

  @override
  Widget build(BuildContext context) {
    final double amplitude = (max - min).abs() < 0.0001 ? 1 : (max - min);
    final double brut = (valeur - min) / amplitude;
    final double ratio = brut.clamp(0.0, 1.0);

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: ratio),
      duration: const Duration(milliseconds: 850),
      curve: Curves.easeOutCubic,
      builder: (BuildContext context, double avancee, Widget? child) {
        return SizedBox(
          width: taille,
          height: taille,
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              CustomPaint(
                size: Size(taille, taille),
                painter: _JaugePainter(
                  progression: avancee,
                  couleur: couleur,
                ),
              ),
              child!,
            ],
          ),
        );
      },
      child: enfant,
    );
  }
}

class _JaugePainter extends CustomPainter {
  const _JaugePainter({required this.progression, required this.couleur});

  final double progression;
  final Color couleur;

  static const double _debut = 0.75 * math.pi;
  static const double _sweep = 1.5 * math.pi;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset centre = Offset(size.width / 2, size.height / 2);
    final double rayon = size.width / 2 - 18;
    final Rect arc = Rect.fromCircle(center: centre, radius: rayon);

    // Halo interieur subtil.
    canvas.drawCircle(
      centre,
      rayon - 16,
      Paint()..color = couleur.withAlpha(14),
    );

    final Paint piste = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14
      ..strokeCap = StrokeCap.round
      ..color = Palette.encre.withAlpha(16);
    canvas.drawArc(arc, _debut, _sweep, false, piste);

    if (progression > 0.005) {
      final Paint avance = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 14
        ..strokeCap = StrokeCap.round
        ..shader = SweepGradient(
          startAngle: _debut,
          endAngle: _debut + _sweep,
          colors: <Color>[couleur.withAlpha(145), couleur],
          transform: const GradientRotation(_debut),
        ).createShader(arc);
      canvas.drawArc(arc, _debut, _sweep * progression, false, avance);
    }

    final double angle = _debut + _sweep * progression;
    final Offset doigt = Offset(
      centre.dx + math.cos(angle) * rayon,
      centre.dy + math.sin(angle) * rayon,
    );
    canvas.drawCircle(doigt, 9, Paint()..color = couleur.withAlpha(45));
    canvas.drawCircle(doigt, 7, Paint()..color = Colors.white);
    canvas.drawCircle(doigt, 4.5, Paint()..color = couleur);
  }

  @override
  bool shouldRepaint(covariant _JaugePainter ancien) =>
      ancien.progression != progression || ancien.couleur != couleur;
}

/// Bandeau de seuils : montre visuellement la zone normale.
class BandeauSeuil extends StatelessWidget {
  const BandeauSeuil({
    super.key,
    required this.min,
    required this.max,
    required this.valeur,
    required this.couleur,
    required this.libelle,
  });

  final double min;
  final double max;
  final double valeur;
  final Color couleur;
  final String libelle;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        final double amplitude = (max - min).abs() < 0.0001 ? 1 : (max - min);
        final double ratio = ((valeur - min) / amplitude).clamp(0.0, 1.0);
        final double largeur = c.maxWidth;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SizedBox(
              height: 14,
              width: largeur,
              child: Stack(
                alignment: Alignment.centerLeft,
                children: <Widget>[
                  Container(
                    height: 10,
                    decoration: BoxDecoration(
                      color: Palette.encre.withAlpha(14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  Container(
                    height: 10,
                    width: largeur,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: <Color>[
                          Palette.menthe.withAlpha(110),
                          Palette.vert.withAlpha(135),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 650),
                    curve: Curves.easeOutCubic,
                    left: (largeur * ratio - 7).clamp(0.0, largeur - 14),
                    child: Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: couleur,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2.5),
                        boxShadow: ombreGlow(couleur, alpha: 90, flou: 6),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text(
                  libelle,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: Palette.brume,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Text(
                  'Zone normale',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: Palette.vert,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
