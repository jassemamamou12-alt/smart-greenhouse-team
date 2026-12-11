import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';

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
