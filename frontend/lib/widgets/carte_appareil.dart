import 'package:material_ui/material_ui.dart';

import '../models/device.dart';
import '../models/measurement.dart';
import '../theme/app_theme.dart';
import 'capteurs.dart';

/// Carte elegante representant une serre connectee.
///
/// Reutilisee par le Dashboard et la liste des appareils. Affiche l'etat
/// de connexion, l'emplacement, une pastille si une commande est en attente,
/// et optionnellement les dernieres mesures des capteurs.
class CarteAppareil extends StatelessWidget {
  const CarteAppareil({
    super.key,
    required this.device,
    this.commandeEnAttente = false,
    this.dernieresMesures = const <Measurement>[],
    this.onTap,
  });

  final Device device;

  /// Ajoute un badge « Commande en attente » sur la carte.
  final bool commandeEnAttente;

  /// Mesures optionnelles affichees en pilules de telemetrie rapide.
  final List<Measurement> dernieresMesures;

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bool actif = device.isActive;
    final bool aAlerte = dernieresMesures.any(
      (Measurement m) => evaluerMesure(m.sensor, m.value) != EtatMesure.normale,
    );

    final Color couleurStatut = !actif
        ? Palette.brume
        : aAlerte
            ? Palette.corail
            : Palette.vert;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(24),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: aAlerte && actif
                    ? Palette.corail.withAlpha(70)
                    : Palette.encre.withAlpha(12),
                width: aAlerte && actif ? 1.3 : 1,
              ),
              boxShadow: ombreDouce(alpha: 16, flou: 20, decalage: const Offset(0, 8)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    // Avatar botanique avec indicateur de statut
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        gradient: actif
                            ? (aAlerte ? Palette.chaud : Palette.doux)
                            : null,
                        color: actif ? null : Palette.brumeDouce,
                        borderRadius: BorderRadius.circular(17),
                      ),
                      child: Stack(
                        alignment: Alignment.center,
                        children: <Widget>[
                          Icon(
                            actif ? Icons.eco_rounded : Icons.eco_outlined,
                            color: couleurStatut,
                            size: 25,
                          ),
                          Positioned(
                            right: 6,
                            bottom: 6,
                            child: Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: couleurStatut,
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.white, width: 2),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Flexible(
                                child: Text(
                                  device.name,
                                  style: const TextStyle(
                                    fontSize: 16.5,
                                    fontWeight: FontWeight.w800,
                                    color: Palette.encre,
                                    letterSpacing: -0.2,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: couleurStatut.withAlpha(22),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  !actif
                                      ? 'Hors ligne'
                                      : aAlerte
                                          ? 'Alerte'
                                          : 'En ligne',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: couleurStatut,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          Row(
                            children: <Widget>[
                              Icon(
                                Icons.place_outlined,
                                size: 14,
                                color: Palette.brume.withAlpha(200),
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  '${device.location ?? "Emplacement inconnu"} · '
                                  '${device.sensors.length} capteur(s)',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: Palette.brume,
                                    fontWeight: FontWeight.w500,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: <Widget>[
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: Palette.sable,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.arrow_forward_ios_rounded,
                            size: 14,
                            color: Palette.encre,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),

                if (commandeEnAttente ||
                    dernieresMesures.isNotEmpty ||
                    device.lastSeenAt != null) ...<Widget>[
                  const SizedBox(height: 12),
                  Divider(color: Palette.encre.withAlpha(10)),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      if (commandeEnAttente)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            gradient: Palette.miel,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: Palette.ambre.withAlpha(110),
                            ),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Icon(
                                Icons.hourglass_top_rounded,
                                size: 13,
                                color: Color(0xFFB45309),
                              ),
                              SizedBox(width: 5),
                              Text(
                                'Commande en attente',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF92400E),
                                ),
                              ),
                            ],
                          ),
                        ),
                      for (final Measurement m in dernieresMesures)
                        _PiluleMesure(measurement: m),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            Icons.schedule_rounded,
                            size: 13,
                            color: Palette.brume.withAlpha(190),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            formaterTempsRelatif(device.lastSeenAt),
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: Palette.brume,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PiluleMesure extends StatelessWidget {
  const _PiluleMesure({required this.measurement});

  final Measurement measurement;

  @override
  Widget build(BuildContext context) {
    final EtatMesure etat = evaluerMesure(measurement.sensor, measurement.value);
    final bool alerte = etat != EtatMesure.normale;
    final Color c = alerte ? Palette.corail : Palette.vertProfond;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: alerte ? Palette.corail.withAlpha(20) : Palette.sable,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: alerte
              ? Palette.corail.withAlpha(80)
              : Palette.encre.withAlpha(14),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            iconePourCapteur(measurement.sensor),
            size: 13,
            color: alerte ? Palette.corail : couleurIdentiteCapteur(measurement.sensor),
          ),
          const SizedBox(width: 4),
          Text(
            '${measurement.value.toStringAsFixed(1)} ${measurement.unit}',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: c,
            ),
          ),
        ],
      ),
    );
  }
}
