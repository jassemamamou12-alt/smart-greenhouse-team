import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/device.dart';
import '../providers/devices_provider.dart';
import '../widgets/carte_appareil.dart';
import '../widgets/etat_vide.dart';
import 'device_details_screen.dart';

/// Ecran 3/7 — liste des serres de l'utilisateur.
///
/// Reutilise le DevicesProvider deja charge par le Dashboard :
/// `Consumer` affiche immediatement les donnees sans nouvel appel.
class DeviceListScreen extends StatelessWidget {
  const DeviceListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Mes appareils')),
      body: Consumer<DevicesProvider>(
        builder: (BuildContext context, DevicesProvider provider, _) {
          if (provider.etat == ChargementEtat.enCours ||
              provider.etat == ChargementEtat.initial) {
            return const Center(child: CircularProgressIndicator());
          }
          final List<Device> devices = provider.devices;
          if (devices.isEmpty) {
            return EtatVide(
              message: 'Aucun appareil pour le moment',
              onReessayer: provider.charger,
            );
          }
          return RefreshIndicator(
            onRefresh: provider.charger,
            child: ListView.builder(
              itemCount: devices.length,
              itemBuilder: (BuildContext context, int index) {
                final Device device = devices[index];
                return CarteAppareil(
                  device: device,
                  commandeEnAttente:
                      provider.aCommandeEnAttente(device.id),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          DeviceDetailsScreen(deviceId: device.id),
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
