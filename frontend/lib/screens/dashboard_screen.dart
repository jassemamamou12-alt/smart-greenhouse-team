import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/device.dart';
import '../models/measurement.dart';
import '../models/sensor.dart';
import '../providers/auth_provider.dart';
import '../providers/devices_provider.dart';
import '../services/api_client.dart';
import '../theme/app_theme.dart';
import '../widgets/badge_statut_api.dart';
import '../widgets/capteurs.dart';
import '../widgets/carte_appareil.dart';
import '../widgets/effets.dart';
import '../widgets/etat_vide.dart';
import '../widgets/graphiques.dart';
import '../widgets/section_titre.dart';
import '../widgets/squelette.dart';
import 'device_details_screen.dart';
import 'sensor_screen.dart';

/// Ecran 2/7 — tableau de bord apres connexion.
///
/// Vue de pilotage centralisee : etat de l'API, resume du parc de serres,
/// alertes agronomiques, telemetrie temps reel avec mini-courbes et acces
/// direct a chaque serre.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  ApiStatus _statusApi = ApiStatus.unknown;
  int? _serreSelectionneeId;
  Timer? _timerSanteApi;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Les donnees sont rafraichies en arriere-plan par le polling du
      // DevicesProvider (2 s avec commande en attente, ~14 s sinon).
      context.read<DevicesProvider>().charger();
      _verifierApi(premierAppel: true);
    });
    // Le badge « API en ligne » est reverifie chaque minute : apres un
    // cold start Render il peut changer sans qu'on recharge l'ecran.
    _timerSanteApi = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) _verifierApi();
    });
  }

  @override
  void dispose() {
    _timerSanteApi?.cancel();
    super.dispose();
  }

  Future<void> _verifierApi({bool premierAppel = false}) async {
    if (premierAppel) setState(() => _statusApi = ApiStatus.checking);
    final bool ok = await context.read<ApiClient>().checkHealth();
    if (!mounted) return;
    final ApiStatus suivant = ok ? ApiStatus.online : ApiStatus.offline;
    // Uniquement si le statut change : evite un clignotement
    // « Connexion... » a chaque minute.
    if (suivant != _statusApi) setState(() => _statusApi = suivant);
  }

  @override
  Widget build(BuildContext context) {
    final AuthProvider auth = context.watch<AuthProvider>();

    return Scaffold(
      backgroundColor: Palette.sable,
      body: Consumer<DevicesProvider>(
        builder: (BuildContext context, DevicesProvider provider, _) {
          return Column(
            children: <Widget>[
              Apparition(
                child: _HeroDashboard(
                  nomUtilisateur: auth.utilisateur?.nom,
                  statusApi: _statusApi,
                  onReverifier: _verifierApi,
                  onReglages: () =>
                      Navigator.pushNamed(context, '/settings'),
                  nombreAppareils: provider.devices.length,
                  nombreActifs: provider.nombreAppareilsActifs(),
                  onTapFlotte: () => Navigator.pushNamed(context, '/devices'),
                ),
              ),
              Expanded(
                child: switch (provider.etat) {
                  ChargementEtat.initial ||
                  ChargementEtat.enCours =>
                    const Center(child: SqueletteCartes()),
                  ChargementEtat.erreur => EtatVide(
                      icone: Icons.cloud_off_rounded,
                      message: provider.messageErreur ?? 'Erreur inconnue',
                      sousTitre:
                          'Vérifiez votre connexion puis relancez le chargement.',
                      onReessayer: provider.charger,
                    ),
                  ChargementEtat.succes => _ContenuDashboard(
                      provider: provider,
                      serreSelectionneeId: _serreSelectionneeId,
                      onSelectSerre: (int id) =>
                          setState(() => _serreSelectionneeId = id),
                      onActualiserTout: () async {
                        await Future.wait<void>(<Future<void>>[
                          provider.charger(),
                          _verifierApi(),
                        ]);
                      },
                    ),
                },
              ),
            ],
          );
        },
      ),
    );
  }
}

class _HeroDashboard extends StatelessWidget {
  const _HeroDashboard({
    required this.nomUtilisateur,
    required this.statusApi,
    required this.onReverifier,
    required this.onReglages,
    required this.nombreAppareils,
    required this.nombreActifs,
    required this.onTapFlotte,
  });

  final String? nomUtilisateur;
  final ApiStatus statusApi;
  final VoidCallback onReverifier;
  final VoidCallback onReglages;
  final int nombreAppareils;
  final int nombreActifs;
  final VoidCallback onTapFlotte;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(34)),
      child: Container(
        width: double.infinity,
        decoration: const BoxDecoration(gradient: Palette.hero),
        child: Stack(
          children: <Widget>[
            Positioned(
              top: -45,
              right: -25,
              child: Container(
                width: 170,
                height: 170,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withAlpha(18),
                ),
              ),
            ),
            Positioned(
              bottom: -35,
              left: -30,
              child: Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Palette.menthe.withAlpha(22),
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
                    // Barre superieure
                    Row(
                      children: <Widget>[
                        Container(
                          padding: const EdgeInsets.all(2.5),
                          decoration: BoxDecoration(
                            color: Colors.white.withAlpha(30),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: Palette.menthe.withAlpha(110),
                            ),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(11),
                            child: Image.asset(
                              'assets/logo.png',
                              width: 34,
                              height: 34,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                nomUtilisateur != null
                                    ? 'Bonjour, $nomUtilisateur'
                                    : 'Smart Greenhouse',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: Colors.white.withAlpha(205),
                                  fontWeight: FontWeight.w600,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                              const Text(
                                'Tableau de bord',
                                style: TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                  letterSpacing: -0.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.refresh_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                          tooltip: 'Revérifier l’API',
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.white.withAlpha(26),
                          ),
                          onPressed: onReverifier,
                        ),
                        const SizedBox(width: 6),
                        IconButton(
                          icon: const Icon(
                            Icons.settings_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                          tooltip: 'Réglages',
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.white.withAlpha(26),
                          ),
                          onPressed: onReglages,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Ligne statut API + Resume flotte cliquable
                    Row(
                      children: <Widget>[
                        Container(
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: StatusBadge(status: statusApi),
                        ),
                        const Spacer(),
                        InkWell(
                          onTap: onTapFlotte,
                          borderRadius: BorderRadius.circular(18),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withAlpha(28),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: Colors.white.withAlpha(55),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                const Icon(
                                  Icons.sensors_rounded,
                                  color: Palette.lime,
                                  size: 18,
                                ),
                                const SizedBox(width: 8),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      '$nombreAppareils appareil(s)',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    Text(
                                      '$nombreActifs actif(s)',
                                      style: TextStyle(
                                        color: Colors.white.withAlpha(210),
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(width: 6),
                                const Icon(
                                  Icons.chevron_right_rounded,
                                  color: Colors.white,
                                  size: 18,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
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

class _ContenuDashboard extends StatelessWidget {
  const _ContenuDashboard({
    required this.provider,
    required this.serreSelectionneeId,
    required this.onSelectSerre,
    required this.onActualiserTout,
  });

  final DevicesProvider provider;
  final int? serreSelectionneeId;
  final ValueChanged<int> onSelectSerre;
  final Future<void> Function() onActualiserTout;

  List<Device> get _serresActives =>
      provider.devices.where((Device d) => d.enLigne).toList();

  Device? get _serrePrincipale {
    if (serreSelectionneeId != null) {
      for (final Device d in _serresActives) {
        if (d.id == serreSelectionneeId) return d;
      }
    }
    return _serresActives.isNotEmpty ? _serresActives.first : null;
  }

  /// Detecte la premiere alerte active pour le bandeau d'attention rapide.
  ({Device device, Measurement measurement})? get _premiereAlerte {
    for (final Device d in _serresActives) {
      for (final Measurement m in provider.dernieresValeurs(d.id)) {
        if (evaluerMesure(m.sensor, m.value) != EtatMesure.normale) {
          return (device: d, measurement: m);
        }
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final Device? serre = _serrePrincipale;
    final List<Measurement> dernieres =
        serre == null ? <Measurement>[] : provider.dernieresValeurs(serre.id);
    final ({Device device, Measurement measurement})? alerte = _premiereAlerte;

    return RefreshIndicator(
      color: Palette.vert,
      // Rafraichissement silencieux : le polling du provider tourne deja
      // en arriere-plan, pas besoin d'afficher le squelette de chargement.
      onRefresh: () => provider.rafraichirSilencieusement(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: <Widget>[
          // Bandeau d'alerte agronomique s'il y a un seuil depasse
          if (alerte != null)
            Apparition(
              child: _BandeauAlerte(
                device: alerte.device,
                measurement: alerte.measurement,
                onTap: () => Navigator.push(
                  context,
                  RouteGlissement<void>(
                    page: DeviceDetailsScreen(deviceId: alerte.device.id),
                  ),
                ),
              ),
            ),

          if (serre != null && dernieres.isNotEmpty) ...<Widget>[
            Apparition(
              delai: 60,
              child: SectionTitre(
                titre: 'Dernières mesures — ${serre.name}',
                sousTitre: serre.location ?? 'Suivi temps réel des capteurs',
                action: 'Détails',
                onAction: () => Navigator.push(
                  context,
                  RouteGlissement<void>(
                    page: DeviceDetailsScreen(deviceId: serre.id),
                  ),
                ),
              ),
            ),

            // Selecteur rapide entre serres actives
            if (_serresActives.length > 1) ...<Widget>[
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: <Widget>[
                    for (final Device d in _serresActives) ...<Widget>[
                      _PiluleSerre(
                        nom: d.location != null
                            ? '${d.name} · ${d.location}'
                            : 'Vue · ${d.name}',
                        selectionnee: d.id == serre.id,
                        onTap: () => onSelectSerre(d.id),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],

            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.22,
              children: <Widget>[
                for (final Measurement m in dernieres)
                  _CarteMesure(
                    measurement: m,
                    historique: provider
                        .mesures(serre.id, m.sensor)
                        .map((Measurement e) => e.value)
                        .toList(),
                    onTap: () {
                      final Sensor sensor = serre.sensors.firstWhere(
                        (Sensor s) => s.type == m.sensor,
                        orElse: () => Sensor(
                          id: m.id,
                          type: m.sensor,
                          unit: m.unit,
                        ),
                      );
                      Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => SensorScreen(
                            deviceId: serre.id,
                            sensor: sensor,
                          ),
                        ),
                      );
                    },
                  ),
              ],
            ),
          ],

          Apparition(
            delai: 140,
            child: SectionTitre(
              titre: 'Appareils',
              sousTitre: 'Touchez une serre pour piloter l’arrosage',
              action: 'Tout voir',
              onAction: () => Navigator.pushNamed(context, '/devices'),
            ),
          ),
          if (provider.devices.isEmpty)
            EtatVide(
              icone: Icons.eco_outlined,
              message: 'Aucune serre enregistrée',
              sousTitre:
                  'Vérifiez que des appareils sont associés à ce compte sur l’API.',
              onReessayer: onActualiserTout,
            )
          else
            for (final MapEntry<int, Device> entree
                in provider.devices.asMap().entries)
              Apparition(
                delai: 190 + (entree.key > 3 ? 3 : entree.key) * 70,
                child: CarteAppareil(
                  device: entree.value,
                  commandeEnAttente:
                      provider.aCommandeEnAttente(entree.value.id),
                  dernieresMesures: entree.value.enLigne
                      ? provider.dernieresValeurs(entree.value.id)
                      : const <Measurement>[],
                  onTap: () => Navigator.push(
                    context,
                    RouteGlissement<void>(
                      page: DeviceDetailsScreen(deviceId: entree.value.id),
                    ),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

class _BandeauAlerte extends StatelessWidget {
  const _BandeauAlerte({
    required this.device,
    required this.measurement,
    required this.onTap,
  });

  final Device device;
  final Measurement measurement;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final EtatMesure etat = evaluerMesure(measurement.sensor, measurement.value);
    final String msg = messagePourEtat(measurement.sensor, etat);

    return Panneau(
      degrade: Palette.chaud,
      bordureCouleur: Palette.corail.withAlpha(80),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      onTap: onTap,
      enfant: Row(
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.warning_amber_rounded,
              color: Palette.corail,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Attention requise · ${device.name}',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: Palette.encre,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${libellePourCapteur(measurement.sensor)} : '
                  '${measurement.value.toStringAsFixed(1)} ${measurement.unit} ($msg)',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: Palette.corail,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.arrow_forward_ios_rounded,
            size: 15,
            color: Palette.corail,
          ),
        ],
      ),
    );
  }
}

class _PiluleSerre extends StatelessWidget {
  const _PiluleSerre({
    required this.nom,
    required this.selectionnee,
    required this.onTap,
  });

  final String nom;
  final bool selectionnee;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          gradient: selectionnee ? Palette.action : null,
          color: selectionnee ? null : Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selectionnee
                ? Colors.transparent
                : Palette.encre.withAlpha(16),
          ),
          boxShadow: selectionnee
              ? ombreGlow(Palette.vert, alpha: 50, flou: 10)
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.eco_rounded,
              size: 14,
              color: selectionnee ? Colors.white : Palette.vert,
            ),
            const SizedBox(width: 6),
            Text(
              nom,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: selectionnee ? Colors.white : Palette.encre,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Carte de telemetrie capteur avec valeur, badge de seuil et mini-courbe.
class _CarteMesure extends StatelessWidget {
  const _CarteMesure({
    required this.measurement,
    required this.historique,
    required this.onTap,
  });

  final Measurement measurement;
  final List<double> historique;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final EtatMesure etat =
        evaluerMesure(measurement.sensor, measurement.value);
    final bool alerte = etat != EtatMesure.normale;
    final Color couleurEtat = couleurPourEtat(etat);
    final Color couleurCourbe =
        alerte ? Palette.corail : couleurIdentiteCapteur(measurement.sensor);

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: alerte
                  ? Palette.corail.withAlpha(70)
                  : Palette.encre.withAlpha(11),
            ),
            boxShadow: ombreDouce(alpha: 15, flou: 18, decalage: const Offset(0, 6)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: couleurCourbe.withAlpha(24),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      iconePourCapteur(measurement.sensor),
                      size: 16,
                      color: couleurCourbe,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      libellePourCapteur(measurement.sensor),
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: Palette.brume,
                        fontWeight: FontWeight.w700,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: <Widget>[
                  Text(
                    measurement.value.toStringAsFixed(1),
                    style: TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.w800,
                      color: alerte ? Palette.corail : Palette.encre,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(width: 3),
                  Text(
                    measurement.unit,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: alerte ? Palette.corail : Palette.brume,
                    ),
                  ),
                  const Spacer(),
                  Icon(
                    iconePourEtat(etat),
                    size: 15,
                    color: couleurEtat,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Sparkline(
                valeurs: historique,
                couleur: couleurCourbe,
                hauteur: 30,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
