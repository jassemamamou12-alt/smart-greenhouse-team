import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Titre de section avec action optionnelle a droite.
class SectionTitre extends StatelessWidget {
  const SectionTitre({
    super.key,
    required this.titre,
    this.sousTitre,
    this.action,
    this.onAction,
  });

  final String titre;
  final String? sousTitre;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  titre,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Palette.encre,
                    letterSpacing: -0.35,
                  ),
                ),
                if (sousTitre != null) ...<Widget>[
                  const SizedBox(height: 2),
                  Text(
                    sousTitre!,
                    style: const TextStyle(
                      fontSize: 13,
                      color: Palette.brume,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (action != null && onAction != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                foregroundColor: Palette.vert,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                textStyle: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              child: Text(action!),
            ),
        ],
      ),
    );
  }
}

/// Carte blanche arrondie avec ombre douce, base de tous les panneaux.
class Panneau extends StatelessWidget {
  const Panneau({
    super.key,
    required this.enfant,
    this.padding = const EdgeInsets.all(18),
    this.degrade,
    this.bordureCouleur,
    this.onTap,
    this.marge = const EdgeInsets.symmetric(vertical: 6),
  });

  final Widget enfant;
  final EdgeInsetsGeometry padding;
  final Gradient? degrade;
  final Color? bordureCouleur;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry marge;

  @override
  Widget build(BuildContext context) {
    final Widget contenu = Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        gradient: degrade,
        color: degrade == null ? Colors.white : null,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: bordureCouleur ?? Palette.encre.withAlpha(11),
        ),
        boxShadow: ombreDouce(alpha: 18, flou: 22),
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: enfant,
      ),
    );

    return Padding(
      padding: marge,
      child: onTap == null
          ? contenu
          : Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(24),
                child: contenu,
              ),
            ),
    );
  }
}

/// Pastille d'etat coloree (actif / inactif / alerte).
class PastilleEtat extends StatelessWidget {
  const PastilleEtat({
    super.key,
    required this.libelle,
    required this.couleur,
    this.icone = Icons.circle,
    this.plein = true,
  });

  final String libelle;
  final Color couleur;
  final IconData icone;
  final bool plein;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: couleur.withAlpha(24),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: couleur.withAlpha(65)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icone, size: 13, color: couleur),
          const SizedBox(width: 5),
          Text(
            libelle,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: couleur,
            ),
          ),
        ],
      ),
    );
  }
}

/// Entete de page en degrade botanique avec orbes decoratifs.
class EnteteDegrade extends StatelessWidget {
  const EnteteDegrade({
    super.key,
    required this.titre,
    this.sousTitre,
    this.badge,
    this.actions = const <Widget>[],
    this.bas,
    this.sansRetour = false,
  });

  final String titre;
  final String? sousTitre;
  final Widget? badge;
  final List<Widget> actions;
  final Widget? bas;
  final bool sansRetour;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32)),
      child: Container(
        width: double.infinity,
        decoration: const BoxDecoration(gradient: Palette.hero),
        child: Stack(
          children: <Widget>[
            Positioned(
              top: -40,
              right: -30,
              child: Container(
                width: 150,
                height: 150,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withAlpha(18),
                ),
              ),
            ),
            Positioned(
              bottom: -25,
              left: -35,
              child: Container(
                width: 110,
                height: 110,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Palette.menthe.withAlpha(20),
                ),
              ),
            ),
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        if (!sansRetour)
                          IconButton(
                            onPressed: () => Navigator.maybePop(context),
                            tooltip: 'Retour',
                            icon: const Icon(
                              Icons.arrow_back_ios_new_rounded,
                              color: Colors.white,
                              size: 18,
                            ),
                            style: IconButton.styleFrom(
                              backgroundColor: Colors.white.withAlpha(26),
                              padding: const EdgeInsets.all(10),
                            ),
                          ),
                        if (badge != null) ...<Widget>[
                          if (!sansRetour) const SizedBox(width: 10),
                          badge!,
                        ],
                        const Spacer(),
                        ...actions,
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      titre,
                      style: const TextStyle(
                        fontSize: 27,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: -0.6,
                        height: 1.15,
                      ),
                    ),
                    if (sousTitre != null) ...<Widget>[
                      const SizedBox(height: 6),
                      Text(
                        sousTitre!,
                        style: TextStyle(
                          fontSize: 13.5,
                          color: Colors.white.withAlpha(210),
                          height: 1.4,
                        ),
                      ),
                    ],
                    if (bas != null) ...<Widget>[
                      const SizedBox(height: 16),
                      bas!,
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
