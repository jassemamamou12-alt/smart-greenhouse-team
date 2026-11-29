import 'package:material_ui/material_ui.dart';

import '../models/device.dart';

/// Ligne de liste representant une serre, employee par le Dashboard
/// et par l'ecran de liste (une seule definition, deux usages).
class CarteAppareil extends StatelessWidget {
  const CarteAppareil({
    super.key,
    required this.device,
    this.commandeEnAttente = false,
    this.onTap,
  });

  final Device device;

  /// Ajoute un badge « commande en attente » sur la carte.
  final bool commandeEnAttente;

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bool actif = device.isActive;
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor:
              actif ? Colors.green.shade100 : Colors.grey.shade300,
          child: Icon(
            Icons.eco,
            color: actif ? Colors.green : Colors.grey,
          ),
        ),
        title: Row(
          children: <Widget>[
            Expanded(child: Text(device.name)),
            if (commandeEnAttente)
              const Chip(
                label: Text(
                  'Commande en attente',
                  style: TextStyle(fontSize: 11),
                ),
                visualDensity: VisualDensity.compact,
                backgroundColor: Colors.orangeAccent,
              ),
          ],
        ),
        subtitle: Text(
          '${device.sensors.length} capteur(s) — '
          '${device.location ?? "emplacement inconnu"}',
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}
