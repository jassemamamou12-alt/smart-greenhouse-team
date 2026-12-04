import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/measurement.dart';
import '../models/sensor.dart';
import '../providers/devices_provider.dart';
import '../widgets/capteurs.dart';
import 'measurement_screen.dart';

/// Ecran 5/7 — valeur courante d'un capteur, avec statut de seuil.
///
/// Separe de l'ecran d'historique (ecran 6) : ici on met en avant la
/// derniere valeur et son etat ; la liste complete reste a part.
class SensorScreen extends StatelessWidget {
  const SensorScreen({super.key, required this.deviceId, required this.sensor});

  final int deviceId;
  final Sensor sensor;

  @override
  Widget build(BuildContext context) {
    final DevicesProvider provider = context.watch<DevicesProvider>();
    final List<Measurement> mesures = provider.mesures(deviceId, sensor.type);
    final Measurement? derniere = mesures.isNotEmpty ? mesures.last : null;

    final EtatMesure etat = derniere == null
        ? EtatMesure.normale
        : evaluerMesure(sensor.type, derniere.value);
    final Color couleur = couleurPourEtat(etat);

    // Pas de mesure : on n'entre jamais dans les statistiques
    // (`reduce` sur une liste vide lancerait une exception).
    if (mesures.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(libellePourCapteur(sensor.type))),
        body: Center(
          child: Text('Aucune mesure pour ${libellePourCapteur(sensor.type)}'),
        ),
      );
    }

    final double mini =
        mesures.map((Measurement m) => m.value).reduce((a, b) => a < b ? a : b);
    final double maxi =
        mesures.map((Measurement m) => m.value).reduce((a, b) => a > b ? a : b);
    final double moyenne =
        mesures.fold<double>(0, (double s, Measurement m) => s + m.value) /
            mesures.length;

    return Scaffold(
      appBar: AppBar(title: Text(libellePourCapteur(sensor.type))),
      body: ListView(
              padding: const EdgeInsets.all(24),
              children: <Widget>[
                Icon(
                  iconePourCapteur(sensor.type),
                  size: 48,
                  color: couleur,
                ),
                const SizedBox(height: 8),
                Text(
                  '${derniere!.value.toStringAsFixed(1)} ${sensor.unit}',
                  style: Theme.of(context)
                      .textTheme
                      .displayMedium
                      ?.copyWith(color: couleur),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 4),
                const Text(
                  'Dernière valeur reçue',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                Center(
                  child: Chip(
                    avatar: Icon(
                      etat == EtatMesure.normale
                          ? Icons.check_circle
                          : Icons.warning,
                      color: couleur,
                      size: 18,
                    ),
                    label: Text(
                      messagePourEtat(sensor.type, etat),
                      style: TextStyle(color: couleur),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Plage normale : ${seuilsCapteurs[sensor.type]?.plage ?? "—"}',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 24),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: _Statistique(
                        libelle: 'Min',
                        valeur: mini,
                        unite: sensor.unit,
                      ),
                    ),
                    Expanded(
                      child: _Statistique(
                        libelle: 'Moyenne',
                        valeur: moyenne,
                        unite: sensor.unit,
                      ),
                    ),
                    Expanded(
                      child: _Statistique(
                        libelle: 'Max',
                        valeur: maxi,
                        unite: sensor.unit,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                OutlinedButton.icon(
                  icon: const Icon(Icons.history),
                  label: const Text('Voir l’historique'),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => MeasurementScreen(
                        deviceId: deviceId,
                        sensor: sensor,
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _Statistique extends StatelessWidget {
  const _Statistique({
    required this.libelle,
    required this.valeur,
    required this.unite,
  });

  final String libelle;
  final double valeur;
  final String unite;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Text(
          '${valeur.toStringAsFixed(1)} $unite',
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        Text(libelle, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
