import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/measurement.dart';
import '../models/sensor.dart';
import '../providers/devices_provider.dart';
import '../widgets/capteurs.dart';

/// Ecran 6/7 — historique brut d'un capteur, du plus recent au plus ancien.
///
/// Vue tabulaire detaillee : la vue graphique (fl_chart) se trouve sur
/// l'ecran 5, conformement a la separation du chapitre 16.9.
class MeasurementScreen extends StatelessWidget {
  const MeasurementScreen({
    super.key,
    required this.deviceId,
    required this.sensor,
  });

  final int deviceId;
  final Sensor sensor;

  @override
  Widget build(BuildContext context) {
    final DevicesProvider provider = context.watch<DevicesProvider>();
    final List<Measurement> mesures =
        provider.mesures(deviceId, sensor.type).reversed.toList();

    return Scaffold(
      appBar: AppBar(
        title: Text('Historique — ${libellePourCapteur(sensor.type)}'),
      ),
      body: mesures.isEmpty
          ? const Center(child: Text('Aucune mesure enregistrée'))
          : RefreshIndicator(
              onRefresh: provider.charger,
              child: ListView.separated(
                itemCount: mesures.length,
                separatorBuilder: (_, _) =>
                    const Divider(height: 1),
                itemBuilder: (BuildContext context, int index) {
                  final Measurement m = mesures[index];
                  final EtatMesure etat =
                      evaluerMesure(sensor.type, m.value);
                  return ListTile(
                    leading: Icon(
                      Icons.circle,
                      size: 12,
                      color: couleurPourEtat(etat),
                    ),
                    title: Text(
                      '${m.value.toStringAsFixed(1)} ${m.unit}',
                      style: TextStyle(
                        color: couleurPourEtat(etat),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      etat == EtatMesure.normale
                          ? 'Normal'
                          : messagePourEtat(sensor.type, etat),
                    ),
                    trailing: Text(_formater(m.measuredAt.toLocal())),
                  );
                },
              ),
            ),
    );
  }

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
}
