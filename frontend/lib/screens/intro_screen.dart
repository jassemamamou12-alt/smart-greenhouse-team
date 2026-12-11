import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../widgets/effets.dart';

/// Ecran d'entree de l'application (splash + presentation).
///
/// Sequence en trois temps, inspirée des entrées « onboarding » modernes :
///  1. fond en dégradé vert, particules douces qui dérivent,
///     logo qui respire (halo pulsé) et titre qui apparait ;
///  2. carte blanche qui monte du bas : accroche, puis les 3 atouts
///     de l'application en cascade ;
///  3. bouton « Commencer » -> écran de connexion (transition maison).
class IntroScreen extends StatefulWidget {
  const IntroScreen({super.key});

  @override
  State<IntroScreen> createState() => _IntroScreenState();
}

class _IntroScreenState extends State<IntroScreen>
    with TickerProviderStateMixin {
  /// Respiration du halo du logo (boucle douce, ~2,4 s).
  late final AnimationController _halo = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat(reverse: true);

  /// Dérive lente des particules d'ambiance du fond.
  late final AnimationController _derive = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 9000),
  )..repeat();

  @override
  void dispose() {
    _halo.dispose();
    _derive.dispose();
    super.dispose();
  }

  void _commencer() {
    Navigator.of(context).pushReplacementNamed('/login');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: Palette.hero),
        child: Stack(
          children: <Widget>[
            Positioned.fill(child: _Particules(animation: _derive)),
            SafeArea(
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints c) {
                  final Column contenu = Column(
                    children: <Widget>[
                      // Un Spacer a besoin de hauteur bornee : on ne l'utilise
                      // que si l'ecran est assez grand, sinon on remonte le
                      // contenu et on laisse le scroll prendre le relais.
                      if (c.maxHeight >= 720) const Spacer(),
                      _Marque(halo: _halo),
                      const SizedBox(height: 34),
                      _CarteIntro(onCommencer: _commencer),
                    ],
                  );
                  return SingleChildScrollView(
                    child: c.maxHeight >= 720
                        ? SizedBox(height: c.maxHeight, child: contenu)
                        : ConstrainedBox(
                            constraints: BoxConstraints(minHeight: c.maxHeight),
                            child: contenu,
                          ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Particles very discrètes qui dérivent dans le dégradé.
class _Particules extends StatelessWidget {
  const _Particules({required this.animation});

  final Animation<double> animation;

  static const List<(double, double, double, double)> _graines = <(double, double, double, double)>[
    // (x %, taille, amplitude, décalage de phase)
    (12, 90, 26, 0.0),
    (78, 130, 34, 0.35),
    (30, 60, 20, 0.6),
    (88, 70, 24, 0.8),
    (52, 110, 30, 0.15),
  ];

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (BuildContext context, Widget? _) {
        final double t = animation.value;
        return Stack(
          children: <Widget>[
            for (final (double x, double taille, double amplitude, double phase)
                in _graines)
              Positioned(
                left: MediaQuery.sizeOf(context).width * x / 100,
                  top: MediaQuery.sizeOf(context).height * (0.10 + 0.16 * phase) +
                    amplitude *
                        (0.5 - 0.5 * math.cos(2 * math.pi * (t + phase))),
                child: Container(
                  width: taille,
                  height: taille,
                  decoration: BoxDecoration(
                    color: Colors.white.withAlpha(14),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Bloc marque : logo pulsé + titre + baseline.
class _Marque extends StatelessWidget {
  const _Marque({required this.halo});

  final Animation<double> halo;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        AnimatedBuilder(
          animation: halo,
          builder: (BuildContext context, Widget? _) {
            final double p = Curves.easeInOut.transform(halo.value);
            return TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0.6, end: 1),
              duration: const Duration(milliseconds: 720),
              curve: Curves.easeOutBack,
              builder: (BuildContext context, double v, Widget? child) {
                return Transform.scale(scale: v, child: child);
              },
              child: Stack(
                alignment: Alignment.center,
                children: <Widget>[
                  // Deux anneaux qui pulsent autour du logo
                  for (int i = 2; i >= 1; i--)
                    Transform.scale(
                      scale: 1 + (0.04 + 0.05 * i) * p,
                      child: Container(
                        width: 112 + i * 34.0,
                        height: 112 + i * 34.0,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white
                                .withAlpha((26 - i * 7).clamp(6, 40).round()),
                          ),
                        ),
                      ),
                    ),
                  // Halo du logo
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white.withAlpha(30),
                      shape: BoxShape.circle,
                      boxShadow: ombreGlow(
                        Palette.lime,
                        alpha: 55 + 65 * p,
                        flou: 18 + 12 * p,
                      ),
                    ),
                    child: ClipOval(
                      child: Image.asset(
                        'assets/logo.png',
                        width: 76,
                        height: 76,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 20),
        Apparition(
          delai: 380,
          child: const Text(
            'Smart Greenhouse',
            style: TextStyle(
              fontSize: 31,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              letterSpacing: -0.6,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Apparition(
          delai: 520,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withAlpha(24),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              'Serre connectée · ESP32 · Temps réel',
              style: TextStyle(
                fontSize: 12.5,
                color: Colors.white.withAlpha(230),
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Carte blanche qui monte du bas : accroche + atouts + CTA.
class _CarteIntro extends StatelessWidget {
  const _CarteIntro({required this.onCommencer});

  final VoidCallback onCommencer;

  static const List<(IconData, String, String, Color)> _atouts =
      <(IconData, String, String, Color)>[
    (
      Icons.bolt_rounded,
      'Temps réel',
      'Mesures ESP32 rafraîchies en direct',
      Palette.ambre,
    ),
    (
      Icons.notifications_active_rounded,
      'Alertes agronomiques',
      'Seuils température et humidité surveillés',
      Palette.corail,
    ),
    (
      Icons.water_drop_rounded,
      'Pilotage à distance',
      'Arrosage et LED horticole en un tap',
      Palette.ciel,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Apparition(
      delai: 700,
      duree: 520,
      decalage: 45,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(22, 12, 24, 24),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(34)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Center(
              child: Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(
                  color: Palette.encre.withAlpha(26),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Apparition(
              delai: 860,
              child: const Text(
                'Pilotez votre serre en temps réel',
                style: TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.w800,
                  color: Palette.encre,
                  letterSpacing: -0.4,
                  height: 1.2,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Apparition(
              delai: 930,
              child: const Text(
                'Suivez vos cultures, recevez les alertes et déclenchez '
                'l’arrosage depuis n’importe où.',
                style: TextStyle(
                  fontSize: 13.5,
                  color: Palette.brume,
                  height: 1.45,
                ),
              ),
            ),
            const SizedBox(height: 18),
            for (final MapEntry<int, (IconData, String, String, Color)> e
                in _atouts.asMap().entries) ...<Widget>[
              Apparition(
                delai: 1010 + e.key * 110,
                child: _LigneAtout(
                  icone: e.value.$1,
                  titre: e.value.$2,
                  sousTitre: e.value.$3,
                  couleur: e.value.$4,
                ),
              ),
              if (e.key < _atouts.length - 1) const SizedBox(height: 12),
            ],
            const SizedBox(height: 24),
            Apparition(
              delai: 1380,
              child: SizedBox(
                width: double.infinity,
                height: 54,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: Palette.action,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: ombreGlow(Palette.vert, alpha: 60, flou: 14),
                  ),
                  child: Appui(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        foregroundColor: Colors.white,
                        textStyle: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      onPressed: onCommencer,
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text('Commencer'),
                          SizedBox(width: 8),
                          Icon(Icons.arrow_forward_rounded, size: 19),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Une ligne « atout » : icône teintée + titre + légende.
class _LigneAtout extends StatelessWidget {
  const _LigneAtout({
    required this.icone,
    required this.titre,
    required this.sousTitre,
    required this.couleur,
  });

  final IconData icone;
  final String titre;
  final String sousTitre;
  final Color couleur;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: couleur.withAlpha(18),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(icone, size: 20, color: couleur),
        ),
        const SizedBox(width: 13),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                titre,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: Palette.encre,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                sousTitre,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: Palette.brume,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
