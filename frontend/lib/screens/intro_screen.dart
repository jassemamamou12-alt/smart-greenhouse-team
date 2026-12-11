import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../widgets/effets.dart';

/// Ecran d'entree cinematique de l'application (splash -> scene animee -> presentation).
///
/// Enchainement fluide inspire des entrees mobiles modernes :
///  1. Splash epure sur fond vert profond : apparition elastique du logo,
///     arc lumineux rotatif et ondes concentriques ;
///  2. Ouverture circulaire (iris) revelant une scene botanique IoT animee
///     (architecture de serre, flux lumineux qui circule le long des capteurs,
///     et pastilles de telemetrie) pendant que le logo glisse vers sa place ;
///  3. Montee de la carte blanche : accroche, 3 atouts en cascade et CTA
///     « Commencer » vers l'ecran de connexion avec transition Hero du logo.
class IntroScreen extends StatefulWidget {
  const IntroScreen({super.key});

  @override
  State<IntroScreen> createState() => _IntroScreenState();
}

class _IntroScreenState extends State<IntroScreen>
    with TickerProviderStateMixin {
  /// Sequence maitresse de l'entree (0 -> 1 en 4,8 s) :
  /// ~0,6 s splash -> ~3,0 s scene serre animee en vedette -> carte blanche.
  late final AnimationController _sequence = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4800),
  );

  bool _demarre = false;
  Duration? _cadrePrecedent;
  int _cadresVifs = 0;
  Timer? _secours;

  /// Boucle douce pour l'arc, le flux IoT et le halo (continue apres l'entree).
  late final AnimationController _ambiance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4200),
  )..repeat();

  /// Respiration du halo autour du logo.
  late final AnimationController _halo = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  )..repeat(reverse: true);

  @override
  void initState() {
    super.initState();
    _surveillerCadre();
    _secours = Timer(const Duration(seconds: 4), _demarrerSequence);
  }

  /// Attend que l'horloge des frames avance reellement avant de lancer
  /// l'animation d'entree (evite un saut lors du warmup Android a froid).
  void _surveillerCadre() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _demarre) return;
      final Duration ts = WidgetsBinding.instance.currentSystemFrameTimeStamp;
      final Duration? precedent = _cadrePrecedent;
      _cadrePrecedent = ts;
      if (precedent != null && ts > precedent) {
        _cadresVifs++;
        if (_cadresVifs >= 2) {
          _demarrerSequence();
          return;
        }
      } else {
        _cadresVifs = 0;
      }
      _surveillerCadre();
    });
  }

  void _demarrerSequence() {
    if (_demarre || !mounted) return;
    _secours?.cancel();
    _sequence.forward();
    setState(() => _demarre = true);
  }

  @override
  void dispose() {
    _secours?.cancel();
    _sequence.dispose();
    _ambiance.dispose();
    _halo.dispose();
    super.dispose();
  }

  void _commencer() {
    Navigator.of(context).pushReplacementNamed('/login');
  }

  double _courbe(double debut, double fin, Curve curve) {
    return curve.transform(Interval(debut, fin).transform(_sequence.value));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Palette.foret,
      body: AnimatedBuilder(
        animation: Listenable.merge(<Listenable>[_sequence, _ambiance, _halo]),
        builder: (BuildContext context, Widget? _) {
          final double popSplash =
              _demarre ? _courbe(0.0, 0.13, Curves.easeOutBack) : 0.0;
          final double iris =
              _demarre ? _courbe(0.13, 0.36, Curves.easeInOutCubic) : 0.0;
          final double glissementLogo =
              _demarre ? _courbe(0.18, 0.42, Curves.easeOutCubic) : 0.0;
          final double apparitionTitre =
              _demarre ? _courbe(0.26, 0.45, Curves.easeOutCubic) : 0.0;
          final double apparitionSousTitre =
              _demarre ? _courbe(0.32, 0.50, Curves.easeOutCubic) : 0.0;
          final double monteeCarte =
              _demarre ? _courbe(0.74, 0.90, Curves.easeOutCubic) : 0.0;

          final double haloPulse = Curves.easeInOut.transform(_halo.value);

          return Stack(
            children: <Widget>[
              // Couche 1 : Fond Splash vert profond (visible des la frame 0)
              Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[Palette.foret, Palette.vertProfond],
                  ),
                ),
              ),

              // Couche 2 : Ouverture circulaire (iris) revelant la scene
              // architecturale animee de la serre + flux IoT en mouvement.
              if (iris > 0.001)
                Positioned.fill(
                  child: ClipPath(
                    clipper: _IrisClipper(progression: iris),
                    child: Container(
                      decoration: const BoxDecoration(gradient: Palette.hero),
                      child: _SceneSerreAnimee(
                        ambiance: _ambiance.value,
                        apparition: iris,
                      ),
                    ),
                  ),
                ),

              // Couche 3 : Splash anneau rotatif + ondes tant que le logo est au centre
              if (_demarre && glissementLogo < 0.98)
                Positioned.fill(
                  child: IgnorePointer(
                    child: Opacity(
                      opacity: (1 - glissementLogo).clamp(0.0, 1.0),
                      child: Center(
                        child: Stack(
                          alignment: Alignment.center,
                          children: <Widget>[
                            _OndeAnneau(
                              progression: _ambiance.value,
                              taille: 148,
                            ),
                            _OndeAnneau(
                              progression: _ambiance.value,
                              taille: 148,
                              decalage: 0.5,
                            ),
                            Transform.rotate(
                              angle: _ambiance.value * 2 * math.pi * 1.8,
                              child: const CustomPaint(
                                size: Size(154, 154),
                                painter: _ArcCourant(),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

              // Couche 4 : Marque (logo qui glisse du centre vers le haut) + carte blanche
              SafeArea(
                child: LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints c) {
                    final bool grandEcran = c.maxHeight >= 700;
                    // Decalage vertical initial pour centrer le logo pendant la phase splash.
                    final double decalageCentre =
                        (c.maxHeight * 0.22).clamp(70.0, 180.0);

                    final Column colonne = Column(
                      children: <Widget>[
                        if (grandEcran) const Spacer(),
                        if (!grandEcran) const SizedBox(height: 18),

                        // Un seul logo continu : pop elastique au centre puis
                        // glissement fluide jusqu'a sa position au-dessus du titre.
                        Transform.translate(
                          offset: Offset(
                            0,
                            decalageCentre * (1 - glissementLogo),
                          ),
                          child: _MarqueContinue(
                            popSplash: popSplash,
                            glissementLogo: glissementLogo,
                            apparitionTitre: apparitionTitre,
                            apparitionSousTitre: apparitionSousTitre,
                            haloPulse: haloPulse,
                          ),
                        ),

                        SizedBox(height: grandEcran ? 28 : 20),

                        // Carte blanche qui monte du bas (comme dans la video)
                        Opacity(
                          opacity: monteeCarte,
                          child: Transform.translate(
                            offset: Offset(0, 72 * (1 - monteeCarte)),
                            child: _CarteIntro(
                              sequence: _sequence.value,
                              demarre: _demarre,
                              onCommencer: _commencer,
                            ),
                          ),
                        ),
                      ],
                    );

                    return SingleChildScrollView(
                      physics: monteeCarte >= 0.99
                          ? const ClampingScrollPhysics()
                          : const NeverScrollableScrollPhysics(),
                      child: grandEcran
                          ? SizedBox(height: c.maxHeight, child: colonne)
                          : ConstrainedBox(
                              constraints: BoxConstraints(minHeight: c.maxHeight),
                              child: colonne,
                            ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Decoupe circulaire qui s'ouvre du centre vers les bords (effet iris de la video).
class _IrisClipper extends CustomClipper<Path> {
  const _IrisClipper({required this.progression});

  final double progression;

  @override
  Path getClip(Size size) {
    final Offset centre = Offset(size.width / 2, size.height * 0.46);
    final double rayonMax = math.sqrt(
      size.width * size.width + size.height * size.height,
    );
    final double rayon = 28 + (rayonMax - 28) * progression;
    return Path()..addOval(Rect.fromCircle(center: centre, radius: rayon));
  }

  @override
  bool shouldReclip(covariant _IrisClipper oldClipper) =>
      oldClipper.progression != progression;
}

/// Scene de serre connectee animee en arriere-plan :
/// grille architecturale, tunnels de serre, circuit lumineux parcouru
/// par une impulsion en continu et pastilles de capteurs flottantes.
class _SceneSerreAnimee extends StatelessWidget {
  const _SceneSerreAnimee({
    required this.ambiance,
    required this.apparition,
  });

  final double ambiance;
  final double apparition;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: <Widget>[
        Positioned.fill(
          child: CustomPaint(
            painter: _SerreScenePainter(
              ambiance: ambiance,
              apparition: apparition,
            ),
          ),
        ),
        // Micro-pastilles flottantes de telemetrie sur la moitie haute
        Positioned(
          top: MediaQuery.paddingOf(context).top + 22,
          left: 20,
          child: _BadgeFlottant(
            icone: Icons.thermostat_rounded,
            texte: '22.4 °C',
            couleur: Palette.lime,
            phase: ambiance,
            opacite: apparition,
          ),
        ),
        Positioned(
          top: MediaQuery.paddingOf(context).top + 38,
          right: 22,
          child: _BadgeFlottant(
            icone: Icons.water_drop_rounded,
            texte: '64 %',
            couleur: Palette.menthe,
            phase: (ambiance + 0.4) % 1.0,
            opacite: apparition,
          ),
        ),
        Positioned(
          top: MediaQuery.paddingOf(context).top + 112,
          right: 32,
          child: _BadgeFlottant(
            icone: Icons.wb_sunny_rounded,
            texte: '82 %',
            couleur: Palette.ambre,
            phase: (ambiance + 0.72) % 1.0,
            opacite: apparition * 0.9,
          ),
        ),
      ],
    );
  }
}

class _BadgeFlottant extends StatelessWidget {
  const _BadgeFlottant({
    required this.icone,
    required this.texte,
    required this.couleur,
    required this.phase,
    required this.opacite,
  });

  final IconData icone;
  final String texte;
  final Color couleur;
  final double phase;
  final double opacite;

  @override
  Widget build(BuildContext context) {
    final double bob = math.sin(phase * 2 * math.pi) * 5;
    return Opacity(
      opacity: opacite.clamp(0.0, 1.0),
      child: Transform.translate(
        offset: Offset(0, bob),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white.withAlpha(20),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: Colors.white.withAlpha(36)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icone, size: 13, color: couleur),
              const SizedBox(width: 5),
              Text(
                texte,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SerreScenePainter extends CustomPainter {
  const _SerreScenePainter({
    required this.ambiance,
    required this.apparition,
  });

  final double ambiance;
  final double apparition;

  @override
  void paint(Canvas canvas, Size size) {
    final double hTop = size.height * 0.56;

    // 1. Halo radial doux au sommet
    canvas.drawCircle(
      Offset(size.width * 0.5, size.height * 0.24),
      size.width * 0.58,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            Palette.menthe.withAlpha((34 * apparition).round()),
            Colors.transparent,
          ],
        ).createShader(
          Rect.fromCircle(
            center: Offset(size.width * 0.5, size.height * 0.24),
            radius: size.width * 0.58,
          ),
        ),
    );

    // 2. Grille architecturale discrete (type plan de serre / carte technique)
    final Paint grillePaint = Paint()
      ..color = Colors.white.withAlpha((13 * apparition).round())
      ..strokeWidth = 1;
    const double pas = 38;
    for (double x = 0; x < size.width; x += pas) {
      canvas.drawLine(Offset(x, 0), Offset(x, hTop), grillePaint);
    }
    for (double y = 0; y < hTop; y += pas) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grillePaint);
    }

    // 3. Arches de serre stylisees en perspective
    final Paint archePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = Palette.menthe.withAlpha((36 * apparition).round());

    for (int i = 0; i < 3; i++) {
      final double dx = (i - 1) * 44.0;
      final Path arche = Path()
        ..moveTo(size.width * 0.14 + dx, hTop * 0.78)
        ..lineTo(size.width * 0.14 + dx, hTop * 0.42)
        ..quadraticBezierTo(
          size.width * 0.5 + dx * 0.5,
          hTop * 0.10,
          size.width * 0.86 + dx * 0.3,
          hTop * 0.42,
        )
        ..lineTo(size.width * 0.86 + dx * 0.3, hTop * 0.78);
      canvas.drawPath(arche, archePaint);
    }

    // 4. Trace IoT / irrigation animee avec impulsion lumineuse en mouvement
    final Path trajet = Path()
      ..moveTo(-20, hTop * 0.68)
      ..cubicTo(
        size.width * 0.24,
        hTop * 0.52,
        size.width * 0.44,
        hTop * 0.80,
        size.width * 0.68,
        hTop * 0.54,
      )
      ..quadraticBezierTo(
        size.width * 0.86,
        hTop * 0.36,
        size.width + 20,
        hTop * 0.48,
      );

    canvas.drawPath(
      trajet,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..color = Palette.lime.withAlpha((48 * apparition).round()),
    );

    final Iterable<PathMetric> metrics = trajet.computeMetrics();
    for (final PathMetric pm in metrics) {
      final double pos = pm.length * ambiance;
      final double debutSillage = math.max(0, pos - pm.length * 0.16);
      final Path sillage = pm.extractPath(debutSillage, pos);
      canvas.drawPath(
        sillage,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.2
          ..strokeCap = StrokeCap.round
          ..color = Palette.lime.withAlpha((190 * apparition).round()),
      );
      final tangent = pm.getTangentForOffset(pos);
      if (tangent != null) {
        canvas.drawCircle(
          tangent.position,
          10,
          Paint()..color = Palette.lime.withAlpha((55 * apparition).round()),
        );
        canvas.drawCircle(
          tangent.position,
          4.5,
          Paint()..color = Colors.white.withAlpha((240 * apparition).round()),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SerreScenePainter oldDelegate) =>
      oldDelegate.ambiance != ambiance || oldDelegate.apparition != apparition;
}

/// Bloc marque continu : un seul logo (avec Hero vers LoginScreen),
/// puis titre et badge qui apparaissent sans saut.
class _MarqueContinue extends StatelessWidget {
  const _MarqueContinue({
    required this.popSplash,
    required this.glissementLogo,
    required this.apparitionTitre,
    required this.apparitionSousTitre,
    required this.haloPulse,
  });

  final double popSplash;
  final double glissementLogo;
  final double apparitionTitre;
  final double apparitionSousTitre;
  final double haloPulse;

  @override
  Widget build(BuildContext context) {
    // Le logo demarre un peu plus grand au splash (1.12) puis se pose a 1.0.
    final double echelle =
        (0.45 + 0.67 * popSplash) * (1.0 - 0.10 * glissementLogo);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Opacity(
          opacity: popSplash.clamp(0.0, 1.0),
          child: Transform.scale(
            scale: echelle.clamp(0.4, 1.25),
            child: Stack(
              alignment: Alignment.center,
              children: <Widget>[
                for (int i = 2; i >= 1; i--)
                  Opacity(
                    opacity: glissementLogo,
                    child: Transform.scale(
                      scale: 1 + (0.04 + 0.05 * i) * haloPulse,
                      child: Container(
                        width: 108 + i * 32.0,
                        height: 108 + i * 32.0,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white
                                .withAlpha((26 - i * 7).clamp(6, 40).round()),
                          ),
                        ),
                      ),
                    ),
                  ),
                Hero(
                  tag: 'smart-greenhouse-logo',
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white.withAlpha(30),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Palette.menthe.withAlpha(110),
                        width: 1.5,
                      ),
                      boxShadow: ombreGlow(
                        Palette.lime,
                        alpha: 55 + 65 * haloPulse,
                        flou: 18 + 12 * haloPulse,
                      ),
                    ),
                    child: ClipOval(
                      child: Image.asset(
                        'assets/logo.png',
                        width: 78,
                        height: 78,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        Opacity(
          opacity: apparitionTitre,
          child: Transform.translate(
            offset: Offset(0, 16 * (1 - apparitionTitre)),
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
        ),
        const SizedBox(height: 10),
        Opacity(
          opacity: apparitionSousTitre,
          child: Transform.translate(
            offset: Offset(0, 12 * (1 - apparitionSousTitre)),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withAlpha(24),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: Colors.white.withAlpha(32)),
              ),
              child: Text(
                'Serre connectée · ESP32 · Temps réel',
                style: TextStyle(
                  fontSize: 12.5,
                  color: Colors.white.withAlpha(235),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Carte blanche qui monte du bas : accroche + atouts en cascade + CTA.
class _CarteIntro extends StatelessWidget {
  const _CarteIntro({
    required this.sequence,
    required this.demarre,
    required this.onCommencer,
  });

  final double sequence;
  final bool demarre;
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

  double _prog(double debut, double fin) {
    if (!demarre) return 0;
    return Curves.easeOutCubic.transform(
      Interval(debut, fin).transform(sequence),
    );
  }

  @override
  Widget build(BuildContext context) {
    final double titreProg = _prog(0.78, 0.88);
    final double boutonProg = _prog(0.90, 1.00);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(22, 12, 24, 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(34)),
        boxShadow: ombreDouce(
          alpha: 40,
          flou: 34,
          decalage: const Offset(0, -10),
        ),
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
          Opacity(
            opacity: titreProg,
            child: Transform.translate(
              offset: Offset(0, 14 * (1 - titreProg)),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Pilotez votre serre en temps réel',
                    style: TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.w800,
                      color: Palette.encre,
                      letterSpacing: -0.4,
                      height: 1.2,
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Suivez vos cultures, recevez les alertes et déclenchez '
                    'l’arrosage depuis n’importe où.',
                    style: TextStyle(
                      fontSize: 13.5,
                      color: Palette.brume,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          for (final MapEntry<int, (IconData, String, String, Color)> e
              in _atouts.asMap().entries) ...<Widget>[
              Builder(
                builder: (BuildContext _) {
                  final double start = 0.82 + e.key * 0.04;
                  final double p = _prog(start, (start + 0.10).clamp(0.0, 1.0));
                return Opacity(
                  opacity: p,
                  child: Transform.translate(
                    offset: Offset(0, 16 * (1 - p)),
                    child: _LigneAtout(
                      icone: e.value.$1,
                      titre: e.value.$2,
                      sousTitre: e.value.$3,
                      couleur: e.value.$4,
                    ),
                  ),
                );
              },
            ),
            if (e.key < _atouts.length - 1) const SizedBox(height: 12),
          ],
          const SizedBox(height: 24),
          Opacity(
            opacity: boutonProg,
            child: Transform.translate(
              offset: Offset(0, 14 * (1 - boutonProg)),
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
          ),
        ],
      ),
    );
  }
}

/// Anneau fin qui s'elargit et s'efface autour du logo pendant le splash.
class _OndeAnneau extends StatelessWidget {
  const _OndeAnneau({
    required this.progression,
    this.taille = 148,
    this.decalage = 0,
  });

  final double progression;
  final double taille;
  final double decalage;

  @override
  Widget build(BuildContext context) {
    final double t = (progression * 1.6 + decalage) % 1;
    final double echelle = 0.55 + 0.85 * t;
    final double opacite = (1 - t) * (1 - t) * 0.55;
    return Transform.scale(
      scale: echelle,
      child: Container(
        width: taille,
        height: taille,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: Colors.white.withAlpha((opacite * 255).round()),
            width: 1.6,
          ),
        ),
      ),
    );
  }
}

/// Arc lumineux « courant » qui tourne autour du logo du splash.
class _ArcCourant extends CustomPainter {
  const _ArcCourant();

  @override
  void paint(Canvas canvas, Size size) {
    final Rect rect = Offset.zero & size;
    final Paint pinceau = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        colors: <Color>[
          Palette.lime.withAlpha(0),
          Palette.lime,
          Colors.white.withAlpha(235),
        ],
        stops: const <double>[0, 0.55, 1],
      ).createShader(rect);
    canvas.drawArc(rect, -1.7, 4.0, false, pinceau);
  }

  @override
  bool shouldRepaint(covariant _ArcCourant oldDelegate) => false;
}

/// Une ligne « atout » : icone teintee + titre + legende.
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
