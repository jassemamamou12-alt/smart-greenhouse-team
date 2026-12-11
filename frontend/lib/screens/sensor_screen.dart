import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/measurement.dart';
import '../models/sensor.dart';
import '../providers/devices_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/capteurs.dart';
import '../widgets/effets.dart';
import '../widgets/etat_vide.dart';
import '../widgets/graphiques.dart';
import '../widgets/section_titre.dart';
import 'measurement_screen.dart';

/// Ecran 5/7 — valeur courante d'un capteur, jauge de seuil et courbe interactive.
class SensorScreen extends StatelessWidget {
  const SensorScreen({super.key, required this.deviceId, required this.sensor});

  final int deviceId;
  final Sensor sensor;

  String _heure(DateTime t) {
    final DateTime local = t.toLocal();
    return '${local.hour.toString().padLeft(2, "0")}:'
        '${local.minute.toString().padLeft(2, "0")}';
  }

  @override
  Widget build(BuildContext context) {
    final DevicesProvider provider = context.watch<DevicesProvider>();
    final List<Measurement> mesures = provider.mesures(deviceId, sensor.type);
    final String titre = libellePourCapteur(sensor.type);

    if (mesures.isEmpty) {
      return Scaffold(
        backgroundColor: Palette.sable,
        body: Column(
          children: <Widget>[
            EnteteDegrade(titre: titre),
            Expanded(
              child: EtatVide(
                icone: iconePourCapteur(sensor.type),
                message: 'Aucune mesure pour $titre',
                onReessayer: provider.charger,
              ),
            ),
          ],
        ),
      );
    }

    final Measurement derniere = mesures.last;
    final EtatMesure etat = evaluerMesure(sensor.type, derniere.value);
    final Color couleur = couleurPourEtat(etat);
    final Color couleurCourbe =
        etat == EtatMesure.normale ? couleurIdentiteCapteur(sensor.type) : couleur;
    final Seuil? seuil = seuilsCapteurs[sensor.type];

    final double mini =
        mesures.map((Measurement m) => m.value).reduce((a, b) => a < b ? a : b);
    final double maxi =
        mesures.map((Measurement m) => m.value).reduce((a, b) => a > b ? a : b);
    final double moyenne =
        mesures.fold<double>(0, (double s, Measurement m) => s + m.value) /
            mesures.length;
    final double delta = derniere.value - moyenne;
    final String signeDelta = delta >= 0 ? '+' : '';

    return Scaffold(
      backgroundColor: Palette.sable,
      body: Column(
        children: <Widget>[
          EnteteDegrade(
            titre: titre,
            sousTitre: 'Plage normale : ${seuil?.plage ?? "—"} · '
                'Relevé ${_heure(derniere.measuredAt)}',
            actions: <Widget>[
              IconButton(
                icon: const Icon(Icons.history_rounded, color: Colors.white),
                tooltip: 'Historique',
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white.withAlpha(26),
                ),
                onPressed: () => Navigator.push(
                  context,
                  RouteGlissement<void>(
                    page: MeasurementScreen(
                      deviceId: deviceId,
                      sensor: sensor,
                    ),
                  ),
                ),
              ),
            ],
          ),
          Expanded(
            child: RefreshIndicator(
              color: Palette.vert,
              onRefresh: provider.charger,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                children: <Widget>[
                  // Panneau jauge circulaire hero
                  Apparition(
                    child: Panneau(
                      padding: const EdgeInsets.fromLTRB(18, 22, 18, 20),
                      enfant: Column(
                        children: <Widget>[
                          JaugeSeuil(
                            valeur: derniere.value,
                            min: seuil?.min ?? mini,
                            max: seuil?.max ?? maxi,
                            couleur: couleur,
                            enfant: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: couleur.withAlpha(22),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    iconePourCapteur(sensor.type),
                                    size: 26,
                                    color: couleur,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                ChiffreAnime(
                                  valeur: derniere.value,
                                  unite: sensor.unit,
                                  style: TextStyle(
                                    fontSize: 30,
                                    fontWeight: FontWeight.w800,
                                    color: couleur,
                                    letterSpacing: -0.8,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                const Text(
                                  'Dernière valeur reçue',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Palette.brume,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          PastilleEtat(
                            libelle: messagePourEtat(sensor.type, etat),
                            couleur: couleur,
                            icone: iconePourEtat(etat),
                          ),
                          if (seuil != null) ...<Widget>[
                            const SizedBox(height: 18),
                            BandeauSeuil(
                              min: seuil.min,
                              max: seuil.max,
                              valeur: derniere.value,
                              couleur: couleur,
                              libelle: 'Plage normale : ${seuil.plage}',
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),

                  // 3 statistiques
                  const SizedBox(height: 6),
                  Apparition(
                    delai: 60,
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: _CarteStatistique(
                            libelle: 'Min',
                            valeur: mini,
                            unite: sensor.unit,
                            icone: Icons.south_east_rounded,
                            couleur: Palette.ciel,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _CarteStatistique(
                            libelle: 'Moyenne',
                            valeur: moyenne,
                            unite: sensor.unit,
                            sousInfo: '$signeDelta${delta.toStringAsFixed(1)} vs act.',
                            icone: Icons.analytics_outlined,
                            couleur: Palette.vert,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _CarteStatistique(
                            libelle: 'Max',
                            valeur: maxi,
                            unite: sensor.unit,
                            icone: Icons.north_east_rounded,
                            couleur: Palette.ambre,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Courbe interactive sur 2 heures
                  Apparition(
                    delai: 130,
                    child: const SectionTitre(
                      titre: 'Tendance sur 2 heures',
                      sousTitre: 'Touchez ou glissez sur la courbe pour inspecter',
                    ),
                  ),
                  Apparition(
                    delai: 160,
                    child: Panneau(
                      enfant: GraphiqueCourbe(
                        valeurs:
                            mesures.map((Measurement m) => m.value).toList(),
                        etiquettes: mesures
                            .map((Measurement m) => _heure(m.measuredAt))
                            .toList(),
                        unite: sensor.unit,
                        couleur: couleurCourbe,
                        seuilMin: seuil?.min,
                        seuilMax: seuil?.max,
                      ),
                    ),
                  ),

                  // Conseil agronomique
                  Apparition(
                    delai: 230,
                    child: const SectionTitre(titre: 'Recommandation'),
                  ),
                  Apparition(
                    delai: 260,
                    child: Panneau(
                      degrade: etat == EtatMesure.normale
                          ? Palette.doux
                          : Palette.chaud,
                      bordureCouleur: couleur.withAlpha(70),
                      enfant: Row(
                        children: <Widget>[
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              etat == EtatMesure.normale
                                  ? Icons.tips_and_updates_rounded
                                  : Icons.spa_rounded,
                              color: couleur,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              conseilPourEtat(sensor.type, etat),
                              style: const TextStyle(
                                fontSize: 13.5,
                                color: Palette.encre,
                                fontWeight: FontWeight.w600,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 14),
                  Apparition(
                    delai: 330,
                    child: Appui(
                      child: SizedBox(
                        width: double.infinity,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: Palette.action,
                            borderRadius: BorderRadius.circular(18),
                            boxShadow:
                                ombreGlow(Palette.vert, alpha: 60, flou: 14),
                          ),
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.transparent,
                              shadowColor: Colors.transparent,
                            ),
                            icon: const Icon(Icons.history_rounded),
                            label: const Text('Voir l’historique'),
                            onPressed: () => Navigator.push(
                              context,
                              RouteGlissement<void>(
                                page: MeasurementScreen(
                                  deviceId: deviceId,
                                  sensor: sensor,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CarteStatistique extends StatelessWidget {
  const _CarteStatistique({
    required this.libelle,
    required this.valeur,
    required this.unite,
    required this.icone,
    required this.couleur,
    this.sousInfo,
  });

  final String libelle;
  final double valeur;
  final String unite;
  final IconData icone;
  final Color couleur;
  final String? sousInfo;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Palette.encre.withAlpha(11)),
        boxShadow: ombreDouce(alpha: 14, flou: 16, decalage: const Offset(0, 6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(icone, size: 15, color: couleur),
              const SizedBox(width: 5),
              Text(
                libelle,
                style: const TextStyle(
                  fontSize: 12,
                  color: Palette.brume,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ChiffreAnime(
            valeur: valeur,
            unite: unite,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: Palette.encre,
              letterSpacing: -0.3,
            ),
          ),
          if (sousInfo != null) ...<Widget>[
            const SizedBox(height: 2),
            Text(
              sousInfo!,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: couleur,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );
  }
}
