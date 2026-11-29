import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/device.dart';
import '../models/measurement.dart';
import '../providers/devices_provider.dart';
import '../services/api_client.dart';
import '../widgets/badge_statut_api.dart';
import '../widgets/capteurs.dart';
import '../widgets/carte_appareil.dart';
import 'device_details_screen.dart';

/// Ecran 2/7 — tableau de bord apres connexion.
///
/// Resumé (nombre d'appareils, appareils actifs), dernieres valeurs
/// de la premiere serre active, puis la liste des serres. Illustration
/// de `Consumer` et des trois etats de chargement (chapitre 16.6).
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  ApiStatus _statusApi = ApiStatus.unknown;

  @override
  void initState() {
    super.initState();
    // Charge une seule fois, apres la premiere frame (context deja pret).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<DevicesProvider>().charger();
      _verifierApi();
    });
  }

  Future<void> _verifierApi() async {
    setState(() => _statusApi = ApiStatus.checking);
    final bool ok = await context.read<ApiClient>().checkHealth();
    if (!mounted) return;
    setState(() => _statusApi = ok ? ApiStatus.online : ApiStatus.offline);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tableau de bord'),
        actions: <Widget>[
          IconButton(
            icon: const Icon(Icons.settings),
            tooltip: 'Réglages',
            onPressed: () => Navigator.pushNamed(context, '/settings'),
          ),
        ],
      ),
      body: Consumer<DevicesProvider>(
        builder: (BuildContext context, DevicesProvider provider, _) {
          switch (provider.etat) {
            case ChargementEtat.initial:
            case ChargementEtat.enCours:
              return const Center(child: CircularProgressIndicator());
            case ChargementEtat.erreur:
              return Center(
                child: Text(provider.messageErreur ?? 'Erreur inconnue'),
              );
            case ChargementEtat.succes:
              return _ContenuDashboard(
                provider: provider,
                statusApi: _statusApi,
                onReverifier: _verifierApi,
              );
          }
        },
      ),
    );
  }
}

class _ContenuDashboard extends StatelessWidget {
  const _ContenuDashboard({
    required this.provider,
    required this.statusApi,
    required this.onReverifier,
  });

  final DevicesProvider provider;
  final ApiStatus statusApi;
  final VoidCallback onReverifier;

  /// Premier appareil actif : source des dernieres valeurs affichees.
  Device? get _serrePrincipale {
    for (final Device d in provider.devices) {
      if (d.isActive) return d;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final int actifs = provider.nombreAppareilsActifs();
    final Device? serre = _serrePrincipale;
    final List<Measurement> dernieres =
        serre == null ? <Measurement>[] : provider.dernieresValeurs(serre.id);

    return RefreshIndicator(
      onRefresh: provider.charger,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Row(
            children: <Widget>[
              StatusBadge(status: statusApi),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.refresh, size: 20),
                tooltip: 'Revérifier l’API',
                onPressed: onReverifier,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              leading: const Icon(Icons.sensors, size: 32),
              title: Text('${provider.devices.length} appareil(s)'),
              subtitle: Text('$actifs actif(s)'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.pushNamed(context, '/devices'),
            ),
          ),
          if (dernieres.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              'Dernières mesures — ${serre!.name}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 1.7,
              children: <Widget>[
                for (final Measurement m in dernieres)
                  _CarteMesure(measurement: m),
              ],
            ),
          ],
          const SizedBox(height: 8),
          Text('Appareils', style: Theme.of(context).textTheme.titleMedium),
          for (final Device device in provider.devices)
            CarteAppareil(
              device: device,
              commandeEnAttente: provider.aCommandeEnAttente(device.id),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => DeviceDetailsScreen(deviceId: device.id),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Valeur courante d'un capteur, coloree selon son seuil.
class _CarteMesure extends StatelessWidget {
  const _CarteMesure({required this.measurement});

  final Measurement measurement;

  @override
  Widget build(BuildContext context) {
    final EtatMesure etat =
        evaluerMesure(measurement.sensor, measurement.value);
    final Color couleur = couleurPourEtat(etat);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(
                  iconePourCapteur(measurement.sensor),
                  size: 18,
                  color: couleur,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    libellePourCapteur(measurement.sensor),
                    style: Theme.of(context).textTheme.bodySmall,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const Spacer(),
            Text(
              '${measurement.value.toStringAsFixed(1)} ${measurement.unit}',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: couleur,
                    fontWeight: FontWeight.bold,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
