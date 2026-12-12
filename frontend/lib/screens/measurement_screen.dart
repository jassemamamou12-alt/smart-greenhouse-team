import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/measurement.dart';
import '../models/sensor.dart';
import '../providers/devices_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/capteurs.dart';
import '../widgets/effets.dart';
import '../widgets/etat_vide.dart';
import '../widgets/section_titre.dart';

enum _FiltreHistorique { tous, normales, alertes }

/// Ecran 6/7 — historique detaille d'un capteur, du plus recent au plus ancien.
class MeasurementScreen extends StatefulWidget {
  const MeasurementScreen({
    super.key,
    required this.deviceId,
    required this.sensor,
  });

  final int deviceId;
  final Sensor sensor;

  @override
  State<MeasurementScreen> createState() => _MeasurementScreenState();
}

class _MeasurementScreenState extends State<MeasurementScreen> {
  _FiltreHistorique _filtre = _FiltreHistorique.tous;

  /// `HH:MM` pour aujourd'hui, `JJ/MM HH:MM` sinon.
  String _formater(DateTime t) {
    final String heure =
        '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    final DateTime now = DateTime.now();
    final bool memeJour =
        t.year == now.year && t.month == now.month && t.day == now.day;
    if (memeJour) return heure;
    return '${t.day.toString().padLeft(2, '0')}/'
        '${t.month.toString().padLeft(2, '0')} $heure';
  }

  @override
  Widget build(BuildContext context) {
    final DevicesProvider provider = context.watch<DevicesProvider>();
    final List<Measurement> mesures =
        provider.mesures(widget.deviceId, widget.sensor.type).reversed.toList();
    final String libelle = libellePourCapteur(widget.sensor.type);
    final Seuil? seuil = seuilsCapteurs[widget.sensor.type];

    final int nbAlertes = mesures
        .where(
          (Measurement m) =>
              evaluerMesure(widget.sensor.type, m.value) != EtatMesure.normale,
        )
        .length;
    final int nbNormales = mesures.length - nbAlertes;

    final List<Measurement> affichees = mesures.where((Measurement m) {
      final EtatMesure etat = evaluerMesure(widget.sensor.type, m.value);
      return switch (_filtre) {
        _FiltreHistorique.tous => true,
        _FiltreHistorique.normales => etat == EtatMesure.normale,
        _FiltreHistorique.alertes => etat != EtatMesure.normale,
      };
    }).toList();

    return Scaffold(
      backgroundColor: Palette.sable,
      body: Column(
        children: <Widget>[
          EnteteDegrade(
            titre: 'Historique — $libelle',
            sousTitre: mesures.isEmpty
                ? 'Aucune mesure enregistrée'
                : '${mesures.length} relevés · Plage normale ${seuil?.plage ?? "—"}',
            bas: mesures.isEmpty
                ? null
                : Apparition(
                    delai: 60,
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: <Widget>[
                          _FiltreBadge(
                            libelle: 'Tous (${mesures.length})',
                            actif: _filtre == _FiltreHistorique.tous,
                            onTap: () =>
                                setState(() => _filtre = _FiltreHistorique.tous),
                          ),
                          const SizedBox(width: 8),
                          _FiltreBadge(
                            libelle: 'Normales ($nbNormales)',
                            actif: _filtre == _FiltreHistorique.normales,
                            onTap: () => setState(
                              () => _filtre = _FiltreHistorique.normales,
                            ),
                          ),
                          const SizedBox(width: 8),
                          _FiltreBadge(
                            libelle: 'Alertes ($nbAlertes)',
                            actif: _filtre == _FiltreHistorique.alertes,
                            onTap: () => setState(
                              () => _filtre = _FiltreHistorique.alertes,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
          ),
          Expanded(
            child: mesures.isEmpty
                ? EtatVide(
                    icone: iconePourCapteur(widget.sensor.type),
                    message: 'Aucune mesure enregistrée',
                    onReessayer: provider.charger,
                  )
                : affichees.isEmpty
                    ? EtatVide(
                        icone: Icons.check_circle_outline_rounded,
                        message: 'Aucun relevé dans ce filtre',
                        sousTitre:
                            'Affichez tous les relevés pour voir l’historique complet.',
                        onReessayer: () =>
                            setState(() => _filtre = _FiltreHistorique.tous),
                      )
                    : RefreshIndicator(
                        color: Palette.vert,
                        onRefresh: provider.charger,
                        child: ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                          itemCount: affichees.length,
                          itemBuilder: (BuildContext context, int index) {
                            final Measurement m = affichees[index];
                            final Measurement? precedente =
                                index + 1 < affichees.length
                                    ? affichees[index + 1]
                                    : null;
                            final double? diff = precedente != null
                                ? m.value - precedente.value
                                : null;
                            final EtatMesure etat =
                                evaluerMesure(widget.sensor.type, m.value);
                            final Color couleur = couleurPourEtat(etat);
                            final bool alerte = etat != EtatMesure.normale;

                            return Apparition(
                              delai: (index > 6 ? 6 : index) * 45,
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 5),
                                child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: alerte
                                        ? Palette.corail.withAlpha(75)
                                        : Palette.encre.withAlpha(11),
                                  ),
                                  boxShadow: ombreDouce(
                                    alpha: 12,
                                    flou: 14,
                                    decalage: const Offset(0, 5),
                                  ),
                                ),
                                child: Row(
                                  children: <Widget>[
                                    Container(
                                      width: 42,
                                      height: 42,
                                      decoration: BoxDecoration(
                                        color: couleur.withAlpha(22),
                                        borderRadius: BorderRadius.circular(13),
                                      ),
                                      child: Icon(
                                        iconePourEtat(etat),
                                        color: couleur,
                                        size: 20,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Row(
                                            children: <Widget>[
                                              Text(
                                                '${m.value.toStringAsFixed(1)} ${m.unit}',
                                                style: TextStyle(
                                                  fontSize: 16.5,
                                                  fontWeight: FontWeight.w800,
                                                  color: alerte
                                                      ? Palette.corail
                                                      : Palette.encre,
                                                ),
                                              ),
                                              if (index == 0 &&
                                                  _filtre ==
                                                      _FiltreHistorique.tous) ...<Widget>[
                                                const SizedBox(width: 8),
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                    vertical: 3,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    gradient: Palette.doux,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            999),
                                                  ),
                                                  child: const Row(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: <Widget>[
                                                      PastilleRespirante(
                                                        couleur: Palette.vert,
                                                        taille: 6,
                                                      ),
                                                      SizedBox(width: 5),
                                                      Text(
                                                        'Dernier',
                                                        style: TextStyle(
                                                          fontSize: 10.5,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          color: Palette
                                                              .vertProfond,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            etat == EtatMesure.normale
                                                ? 'Normal'
                                                : messagePourEtat(
                                                    widget.sensor.type,
                                                    etat,
                                                  ),
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w600,
                                              color: alerte
                                                  ? Palette.corail
                                                  : Palette.brume,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: <Widget>[
                                        Text(
                                          _formater(m.measuredAt.toLocal()),
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                            color: Palette.encre,
                                          ),
                                        ),
                                        if (diff != null) ...<Widget>[
                                          const SizedBox(height: 3),
                                          Text(
                                            '${diff >= 0 ? "+" : ""}${diff.toStringAsFixed(1)} ${m.unit}',
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w600,
                                              color: diff.abs() < 0.05
                                                  ? Palette.brume
                                                  : diff > 0
                                                      ? Palette.vert
                                                      : Palette.ciel,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}

class _FiltreBadge extends StatelessWidget {
  const _FiltreBadge({
    required this.libelle,
    required this.actif,
    required this.onTap,
  });

  final String libelle;
  final bool actif;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Appui(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
          decoration: BoxDecoration(
            color: actif ? Colors.white : Colors.white.withAlpha(28),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: actif ? Colors.white : Colors.white.withAlpha(55),
            ),
          ),
          child: Text(
            libelle,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: actif ? Palette.vertProfond : Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}
