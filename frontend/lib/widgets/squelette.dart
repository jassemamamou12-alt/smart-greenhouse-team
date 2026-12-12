import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Boite-grise qui scintille (effet « shimmer ») affichee pendant le
/// chargement, plus engageant qu'un simple indicateur circulaire.
class Squelette extends StatefulWidget {
  const Squelette({
    super.key,
    this.largeur,
    this.hauteur = 14,
    this.rayon = 8,
  });

  final double? largeur;
  final double hauteur;
  final double rayon;

  @override
  State<Squelette> createState() => _SqueletteState();
}

class _SqueletteState extends State<Squelette>
    with SingleTickerProviderStateMixin {
  late final AnimationController _balayage = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..repeat();

  @override
  void dispose() {
    _balayage.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _balayage,
      builder: (BuildContext context, Widget? _) {
        final double t = _balayage.value;
        return Container(
          width: widget.largeur,
          height: widget.hauteur,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.rayon),
            gradient: LinearGradient(
              begin: Alignment(-1 + 2 * t, 0),
              end: Alignment(1 + 2 * t, 0),
              colors: const <Color>[
                Palette.brumeDouce,
                Palette.craie,
                Palette.brumeDouce,
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Squelette complet en forme de cartes de serre : avatar rond, titres et
/// pilules, calque sur la mise en page reelle de `CarteAppareil`.
class SqueletteCartes extends StatelessWidget {
  const SqueletteCartes({super.key, this.nombre = 3});

  final int nombre;

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      itemCount: nombre,
      itemBuilder: (BuildContext context, int i) => const Padding(
        padding: EdgeInsets.symmetric(vertical: 6),
        child: _CarteSquelette(),
      ),
    );
  }
}

class _CarteSquelette extends StatelessWidget {
  const _CarteSquelette();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Palette.encre.withAlpha(10)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Squelette(largeur: 50, hauteur: 50, rayon: 17),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Squelette(largeur: 140, hauteur: 15),
                    const SizedBox(height: 8),
                    const Squelette(largeur: 95, hauteur: 11),
                  ],
                ),
              ),
              const Squelette(largeur: 58, hauteur: 20, rayon: 999),
            ],
          ),
          const SizedBox(height: 14),
          const Squelette(largeur: double.infinity, hauteur: 1, rayon: 0),
          const SizedBox(height: 12),
          const Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              Squelette(largeur: 78, hauteur: 24, rayon: 999),
              Squelette(largeur: 78, hauteur: 24, rayon: 999),
              Squelette(largeur: 110, hauteur: 24, rayon: 999),
            ],
          ),
        ],
      ),
    );
  }
}
