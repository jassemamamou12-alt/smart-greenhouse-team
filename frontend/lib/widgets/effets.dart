import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Transition d'ecran : fondu + glissement lateral discret vers la gauche.
///
/// Remplace les `MaterialPageRoute` standards pour un rendu plus « premium »
/// sur toutes les navigations (liste -> detail -> capteur -> historique).
class RouteGlissement<T> extends PageRouteBuilder<T> {
  RouteGlissement({required Widget page, super.settings})
      : super(
          transitionDuration: const Duration(milliseconds: 340),
          reverseTransitionDuration: const Duration(milliseconds: 260),
          pageBuilder:
              (BuildContext _, Animation<double> _, Animation<double> _) =>
                  page,
          transitionsBuilder:
              (BuildContext _, Animation<double> animation,
                  Animation<double> _, Widget child) {
            final Animation<double> courbe = CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
            );
            return FadeTransition(
              opacity: courbe,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0.06, 0),
                  end: Offset.zero,
                ).animate(courbe),
                child: child,
              ),
            );
          },
        );
}

/// Entree echelonnee : le contenu apparait en fondu + glissement vers le
/// haut, avec un decalage en millisecondes ([delai]) pour cascade.
///
/// Une seule animation, lancee a l'insertion dans l'arbre (aucune boucle).
class Apparition extends StatefulWidget {
  const Apparition({
    super.key,
    required this.child,
    this.delai = 0,
    this.duree = 420,
    this.decalage = 16,
  });

  final Widget child;

  /// Decalage avant le debut de l'animation (ms).
  final int delai;

  /// Duree de l'animation (ms), apres le decalage.
  final int duree;

  /// Amplitude du glissement, en % de la hauteur du contenu.
  final double decalage;

  @override
  State<Apparition> createState() => _ApparitionState();
}

class _ApparitionState extends State<Apparition>
    with SingleTickerProviderStateMixin {
  // Le decalage est gere par un Interval dans la meme animation : aucun
  // Timer, donc aucun residu apres la destruction de l'arbre (tests).
  late final AnimationController _progression = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: widget.delai + widget.duree),
  )..forward();

  @override
  void dispose() {
    _progression.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final int total = widget.delai + widget.duree;
    final Animation<double> courbe = CurvedAnimation(
      parent: _progression,
      curve: Interval(
        widget.delai <= 0 ? 0 : widget.delai / total,
        1,
        curve: Curves.easeOutCubic,
      ),
    );
    return FadeTransition(
      opacity: courbe,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: Offset(0, widget.decalage / 100),
          end: Offset.zero,
        ).animate(courbe),
        child: widget.child,
      ),
    );
  }
}

/// Pastille d'etat « en ligne » qui respire en boucle : le point grossit
/// legerement et son halo pulse, pour signaler le temps reel.
///
/// Meme language visuel que `StatusBadge` (respiration ~1,4 s).
class PastilleRespirante extends StatefulWidget {
  const PastilleRespirante({
    super.key,
    required this.couleur,
    this.taille = 8,
    this.avecBordure = false,
    this.actif = true,
  });

  /// Couleur du point (et de son halo).
  final Color couleur;

  /// Diametre du point, en pixels.
  final double taille;

  /// Ajoute un contour blanc (pastille sur avatar colore).
  final bool avecBordure;

  /// `false` pour figer la pastille (hors ligne).
  final bool actif;

  @override
  State<PastilleRespirante> createState() => _PastilleRespiranteState();
}

class _PastilleRespiranteState extends State<PastilleRespirante>
    with SingleTickerProviderStateMixin {
  late final AnimationController _respiration = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void initState() {
    super.initState();
    if (widget.actif) _respiration.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant PastilleRespirante oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.actif) {
      if (!_respiration.isAnimating) _respiration.repeat(reverse: true);
    } else if (_respiration.isAnimating) {
      _respiration.stop();
      _respiration.value = 0;
    }
  }

  @override
  void dispose() {
    _respiration.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _respiration,
      builder: (BuildContext context, Widget? _) {
        final double pulse = Curves.easeInOut.transform(_respiration.value);
        return Transform.scale(
          scale: widget.actif ? 1 + 0.3 * pulse : 1,
          child: Container(
            width: widget.taille,
            height: widget.taille,
            decoration: BoxDecoration(
              color: widget.couleur,
              shape: BoxShape.circle,
              border: widget.avecBordure
                  ? Border.all(color: Colors.white, width: 2)
                  : null,
              boxShadow: widget.actif
                  ? <BoxShadow>[
                      BoxShadow(
                        color: widget.couleur
                            .withAlpha((70 + 80 * pulse).round()),
                        blurRadius: 3 + 4 * pulse,
                        spreadRadius: 0.5 + 1.5 * pulse,
                      ),
                    ]
                  : null,
            ),
          ),
        );
      },
    );
  }
}

/// Chiffre qui « defile » de 0 jusqu'a la valeur cible a l'ouverture de
/// l'ecran, puis s'adoucit doucement quand la valeur change (polling).
class ChiffreAnime extends StatelessWidget {
  const ChiffreAnime({
    super.key,
    required this.valeur,
    required this.unite,
    required this.style,
    this.decimales = 1,
    this.duree = 700,
  });

  /// Valeur finale a afficher.
  final double valeur;

  /// Unite affichee apres le chiffre (ex. `°C`).
  final String unite;

  /// Style du texte (meme usage que le `Text` remplace).
  final TextStyle style;

  /// Nombre de decimales.
  final int decimales;

  /// Duree de l'animation (ms).
  final int duree;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: valeur),
      duration: Duration(milliseconds: duree),
      curve: Curves.easeOutCubic,
      builder: (BuildContext context, double progression, Widget? _) {
        return Text(
          '${progression.toStringAsFixed(decimales)} $unite',
          style: style,
        );
      },
    );
  }
}

/// Effet d'appui sur un bouton : legere enfoncure (echelle) + retour
/// haptique. Utilise un `Listener` (sans arena de gestes) pour ne jamais
/// interferer avec le `onTap` du bouton imbrique.
class Appui extends StatefulWidget {
  const Appui({super.key, required this.child, this.intensite = 0.96});

  final Widget child;

  /// Echelle atteinte pendant l'appui.
  final double intensite;

  @override
  State<Appui> createState() => _AppuiState();
}

class _AppuiState extends State<Appui> {
  bool _enfonce = false;

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) {
        HapticFeedback.lightImpact();
        if (mounted) setState(() => _enfonce = true);
      },
      onPointerUp: (_) => setState(() => _enfonce = false),
      onPointerCancel: (_) => setState(() => _enfonce = false),
      child: AnimatedScale(
        scale: _enfonce ? widget.intensite : 1,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

/// Arriere-plan anime signature de Smart Greenhouse (meme langage visuel
/// que l'ecran d'entree : grille architecturale, arches de serre, orbes qui
/// derivent doucement et impulsion lumineuse parcourant le circuit IoT).
class FondSerreAnime extends StatefulWidget {
  const FondSerreAnime({
    super.key,
    this.nombreArches = 2,
    this.opacite = 1.0,
  });

  final int nombreArches;
  final double opacite;

  @override
  State<FondSerreAnime> createState() => _FondSerreAnimeState();
}

class _FondSerreAnimeState extends State<FondSerreAnime>
    with SingleTickerProviderStateMixin {
  late final AnimationController _boucle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 5200),
  )..repeat();

  @override
  void dispose() {
    _boucle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _boucle,
        builder: (BuildContext context, Widget? _) {
          return CustomPaint(
            painter: _FondSerrePainter(
              progression: _boucle.value,
              nombreArches: widget.nombreArches,
              opacite: widget.opacite,
            ),
          );
        },
      ),
    );
  }
}

class _FondSerrePainter extends CustomPainter {
  const _FondSerrePainter({
    required this.progression,
    required this.nombreArches,
    required this.opacite,
  });

  final double progression;
  final int nombreArches;
  final double opacite;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final double a = opacite.clamp(0.0, 1.0);

    // 1. Orbes lumineuses en derive douce
    final double dy1 = math.sin(progression * 2 * math.pi) * 10;
    final double dy2 = math.cos(progression * 2 * math.pi) * 8;
    canvas.drawCircle(
      Offset(size.width * 0.88, size.height * 0.18 + dy1),
      size.height * 0.42,
      Paint()..color = Colors.white.withAlpha((16 * a).round()),
    );
    canvas.drawCircle(
      Offset(size.width * 0.10, size.height * 0.88 + dy2),
      size.height * 0.34,
      Paint()..color = Palette.menthe.withAlpha((20 * a).round()),
    );

    // 2. Grille architecturale legere
    final Paint grille = Paint()
      ..color = Colors.white.withAlpha((11 * a).round())
      ..strokeWidth = 1;
    const double pas = 36;
    for (double x = 0; x < size.width; x += pas) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grille);
    }
    for (double y = 0; y < size.height; y += pas) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grille);
    }

    // 3. Arches de serre stylisees
    final Paint archePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = Palette.menthe.withAlpha((28 * a).round());
    for (int i = 0; i < nombreArches; i++) {
      final double dx = (i - (nombreArches - 1) / 2) * 38.0;
      final Path arche = Path()
        ..moveTo(size.width * 0.18 + dx, size.height * 0.94)
        ..lineTo(size.width * 0.18 + dx, size.height * 0.50)
        ..quadraticBezierTo(
          size.width * 0.54 + dx * 0.4,
          size.height * 0.12,
          size.width * 0.88 + dx * 0.3,
          size.height * 0.50,
        )
        ..lineTo(size.width * 0.88 + dx * 0.3, size.height * 0.94);
      canvas.drawPath(arche, archePaint);
    }

    // 4. Circuit IoT lumineux parcouru par une impulsion continue
    final Path trajet = Path()
      ..moveTo(-16, size.height * 0.78)
      ..cubicTo(
        size.width * 0.25,
        size.height * 0.55,
        size.width * 0.48,
        size.height * 0.92,
        size.width * 0.74,
        size.height * 0.60,
      )
      ..quadraticBezierTo(
        size.width * 0.90,
        size.height * 0.40,
        size.width + 16,
        size.height * 0.52,
      );

    canvas.drawPath(
      trajet,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..color = Palette.lime.withAlpha((42 * a).round()),
    );

    for (final PathMetric pm in trajet.computeMetrics()) {
      final double pos = pm.length * progression;
      final double debutSillage = math.max(0, pos - pm.length * 0.18);
      final Path sillage = pm.extractPath(debutSillage, pos);
      canvas.drawPath(
        sillage,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.8
          ..strokeCap = StrokeCap.round
          ..color = Palette.lime.withAlpha((185 * a).round()),
      );
      final tangent = pm.getTangentForOffset(pos);
      if (tangent != null) {
        canvas.drawCircle(
          tangent.position,
          8,
          Paint()..color = Palette.lime.withAlpha((52 * a).round()),
        );
        canvas.drawCircle(
          tangent.position,
          3.6,
          Paint()..color = Colors.white.withAlpha((235 * a).round()),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _FondSerrePainter oldDelegate) =>
      oldDelegate.progression != progression ||
      oldDelegate.nombreArches != nombreArches ||
      oldDelegate.opacite != opacite;
}
