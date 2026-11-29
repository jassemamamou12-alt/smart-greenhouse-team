import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/command.dart';
import '../models/device.dart';
import '../models/sensor.dart';
import '../providers/devices_provider.dart';
import '../widgets/capteurs.dart';
import '../widgets/etat_vide.dart';
import 'sensor_screen.dart';

/// Ecran 4/7 — detail d'une serre : informations, commandes, capteurs.
///
/// Reçoit un `deviceId` et relit l'appareil dans le provider a chaque
/// reconstruction : le provider reste la source unique de verite,
/// l'ecran affiche donc toujours la version la plus recente.
class DeviceDetailsScreen extends StatelessWidget {
  const DeviceDetailsScreen({super.key, required this.deviceId});

  final int deviceId;

  @override
  Widget build(BuildContext context) {
    final DevicesProvider provider = context.watch<DevicesProvider>();
    final Device? device = provider.deviceParId(deviceId);

    if (device == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Appareil')),
        body: EtatVide(
          message: 'Appareil introuvable',
          onReessayer: () => Navigator.pop(context),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(device.name)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Emplacement : ${device.location ?? "non renseigné"}',
                  ),
                  Text(
                    'État : ${device.isActive ? "actif" : "inactif"}',
                    style: TextStyle(
                      color: device.isActive ? Colors.green : Colors.red,
                    ),
                  ),
                  Text(
                    'Dernière connexion : '
                    '${device.lastSeenAt?.toLocal().toString().substring(0, 16) ?? "jamais"}',
                  ),
                ],
              ),
            ),
          ),
          if (device.sensors.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            _CarteCommandes(device: device),
            const SizedBox(height: 8),
            Text('Capteurs', style: Theme.of(context).textTheme.titleMedium),
            for (final Sensor sensor in device.sensors)
              Card(
                child: ListTile(
                  leading: Icon(
                    iconePourCapteur(sensor.type),
                    color: Colors.green,
                  ),
                  title: Text(libellePourCapteur(sensor.type)),
                  subtitle: Text('Plage normale : '
                      '${seuilsCapteurs[sensor.type]?.plage ?? "—"}'),
                  trailing: Text(sensor.unit),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => SensorScreen(
                        deviceId: device.id,
                        sensor: sensor,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// Carte « Commandes » : historique des commandes de la serre et
/// boutons d'arrosage a distance (exigence EF4 du cahier des charges).
class _CarteCommandes extends StatefulWidget {
  const _CarteCommandes({required this.device});

  final Device device;

  @override
  State<_CarteCommandes> createState() => _CarteCommandesState();
}

class _CarteCommandesState extends State<_CarteCommandes> {
  bool _envoiEnCours = false;

  Future<void> _creer({
    required String action,
    int? durationSeconds,
  }) async {
    if (_envoiEnCours) return; // bouton desactive pendant l'envoi
    setState(() => _envoiEnCours = true);

    final DevicesProvider provider = context.read<DevicesProvider>();
    await provider.creerCommande(
      deviceId: widget.device.id,
      actuator: 'pump',
      action: action,
      durationSeconds: durationSeconds,
    );

    if (!mounted) return;
    setState(() => _envoiEnCours = false);
  }

  @override
  Widget build(BuildContext context) {
    final DevicesProvider provider = context.watch<DevicesProvider>();
    final List<Command> commandes = provider.commandesDe(widget.device.id);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('Commandes', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Expanded(
                  child: _envoiEnCours
                      ? const Center(child: CircularProgressIndicator())
                      : FilledButton.icon(
                          icon: const Icon(Icons.water_drop),
                          label: const Text('Arroser maintenant'),
                          onPressed: () => _creer(
                            action: 'on',
                            durationSeconds: 300,
                          ),
                        ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.stop),
                    label: const Text('Stopper'),
                    onPressed: _envoiEnCours
                        ? null
                        : () => _creer(action: 'off'),
                  ),
                ),
              ],
            ),
            if (commandes.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              for (final Command c in commandes.take(4))
                ListTile(
                  dense: true,
                  leading: Icon(
                    c.estEnAttente
                        ? Icons.hourglass_top
                        : c.estExecutee
                            ? Icons.check_circle
                            : Icons.error,
                    color: c.estEnAttente
                        ? Colors.orange
                        : c.estExecutee
                            ? Colors.green
                            : Colors.red,
                  ),
                  title: Text(
                    c.actuator == 'pump' ? 'Pompe' : 'LED — ${c.action}',
                  ),
                  subtitle: Text(
                    c.estEnAttente
                        ? 'En attente de l’ESP32…'
                        : c.estExecutee
                            ? 'Exécutée'
                            : 'Échec',
                  ),
                  trailing: Text(
                    '${c.createdAt.toLocal().hour.toString().padLeft(2, "0")}'
                    ':${c.createdAt.toLocal().minute.toString().padLeft(2, "0")}',
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
