import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/command.dart';
import '../models/device.dart';
import '../models/measurement.dart';
import '../models/sensor.dart';
import '../providers/devices_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/capteurs.dart';
import '../widgets/effets.dart';
import '../widgets/etat_vide.dart';
import '../widgets/graphiques.dart';
import '../widgets/section_titre.dart';
import 'sensor_screen.dart';

/// Ecran 4/7 — detail d'une serre : informations, studio de commandes, capteurs.
class DeviceDetailsScreen extends StatelessWidget {
  const DeviceDetailsScreen({super.key, required this.deviceId});

  final int deviceId;

  @override
  Widget build(BuildContext context) {
    final DevicesProvider provider = context.watch<DevicesProvider>();
    final Device? device = provider.deviceParId(deviceId);

    if (device == null) {
      return Scaffold(
        backgroundColor: Palette.sable,
        body: Column(
          children: <Widget>[
            const EnteteDegrade(titre: 'Appareil'),
            Expanded(
              child: EtatVide(
                icone: Icons.search_off_rounded,
                message: 'Appareil introuvable',
                onReessayer: () => Navigator.pop(context),
              ),
            ),
          ],
        ),
      );
    }

    final List<Measurement> dernieres =
        device.enLigne ? provider.dernieresValeurs(device.id) : <Measurement>[];
    final int alertes = dernieres
        .where(
          (Measurement m) =>
              evaluerMesure(m.sensor, m.value) != EtatMesure.normale,
        )
        .length;

    return Scaffold(
      backgroundColor: Palette.sable,
      body: Column(
        children: <Widget>[
          EnteteDegrade(
            titre: device.name,
            sousTitre:
                '${device.location ?? "Emplacement non renseigné"} · '
                '${formaterTempsRelatif(device.lastSeenAt)}',
            badge: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.white.withAlpha(28),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: Colors.white.withAlpha(55)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  PastilleRespirante(
                    couleur: device.enLigne ? Palette.lime : Colors.white60,
                    actif: device.enLigne,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    device.enLigne ? 'En ligne' : 'Hors ligne',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            actions: <Widget>[
              if (device.sensors.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: alertes > 0
                        ? Palette.corail.withAlpha(220)
                        : Colors.white.withAlpha(28),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    alertes > 0
                        ? '$alertes alerte(s)'
                        : '${device.sensors.length} capteur(s) OK',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              children: <Widget>[
                // Carte informations techniques
                Apparition(
                  child: Panneau(
                    enfant: Column(
                      children: <Widget>[
                        _LigneInfo(
                          icone: Icons.place_outlined,
                          libelle: 'Emplacement',
                          valeur: device.location ?? 'non renseigné',
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 10),
                          child: Divider(),
                        ),
                        _LigneInfo(
                          icone: Icons.power_settings_new_rounded,
                          libelle: 'État',
                          valeur: device.enLigne ? 'en ligne' : 'hors ligne',
                          couleurValeur:
                              device.enLigne ? Palette.vert : Palette.corail,
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 10),
                          child: Divider(),
                        ),
                        _LigneInfo(
                          icone: Icons.schedule_rounded,
                          libelle: 'Dernière connexion',
                          valeur: device.lastSeenAt
                                  ?.toLocal()
                                  .toString()
                                  .substring(0, 16) ??
                              'jamais',
                        ),
                      ],
                    ),
                  ),
                ),

                if (device.sensors.isNotEmpty) ...<Widget>[
                  Apparition(
                    delai: 60,
                    child: const SectionTitre(
                      titre: 'Pilotage à distance',
                      sousTitre: 'Pompe d’irrigation et éclairage horticole',
                    ),
                  ),
                  Apparition(
                    delai: 100,
                    child: _CarteCommandes(device: device),
                  ),

                  Apparition(
                    delai: 140,
                    child: const SectionTitre(
                      titre: 'Capteurs',
                      sousTitre: 'Touchez un capteur pour analyser sa courbe',
                    ),
                  ),
                  for (final MapEntry<int, Sensor> entree
                      in device.sensors.asMap().entries)
                    Apparition(
                      delai: 180 + (entree.key > 4 ? 4 : entree.key) * 50,
                      child: _CarteCapteur(
                        device: device,
                        sensor: entree.value,
                        mesures:
                            provider.mesures(device.id, entree.value.type),
                      ),
                    ),
                ] else ...<Widget>[
                  const SizedBox(height: 12),
                  Panneau(
                    degrade: Palette.miel,
                    bordureCouleur: Palette.ambre.withAlpha(80),
                    enfant: const Row(
                      children: <Widget>[
                        Icon(
                          Icons.sensors_off_rounded,
                          color: Color(0xFFB45309),
                          size: 28,
                        ),
                        SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'En attente de première télémétrie',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14.5,
                                  color: Palette.encre,
                                ),
                              ),
                              SizedBox(height: 4),
                              Text(
                                'Cet appareil n’a pas encore transmis de capteur. '
                                'Vérifiez l’alimentation de l’ESP32.',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: Palette.brume,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LigneInfo extends StatelessWidget {
  const _LigneInfo({
    required this.icone,
    required this.libelle,
    required this.valeur,
    this.couleurValeur,
  });

  final IconData icone;
  final String libelle;
  final String valeur;
  final Color? couleurValeur;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Palette.sable,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(icone, size: 18, color: Palette.vertProfond),
        ),
        const SizedBox(width: 12),
        Text(
          libelle,
          style: const TextStyle(
            fontSize: 13.5,
            color: Palette.brume,
            fontWeight: FontWeight.w600,
          ),
        ),
        const Spacer(),
        Text(
          valeur,
          style: TextStyle(
            fontSize: 13.5,
            color: couleurValeur ?? Palette.encre,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _CarteCapteur extends StatelessWidget {
  const _CarteCapteur({
    required this.device,
    required this.sensor,
    required this.mesures,
  });

  final Device device;
  final Sensor sensor;
  final List<Measurement> mesures;

  @override
  Widget build(BuildContext context) {
    final Measurement? derniere = mesures.isNotEmpty ? mesures.last : null;
    final EtatMesure etat = derniere == null
        ? EtatMesure.normale
        : evaluerMesure(sensor.type, derniere.value);
    final Color couleurIdentite = couleurIdentiteCapteur(sensor.type);
    final Color couleurEtat = couleurPourEtat(etat);
    final bool alerte = etat != EtatMesure.normale;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Card(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(
            color: alerte
                ? Palette.corail.withAlpha(80)
                : Palette.encre.withAlpha(11),
          ),
        ),
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 8,
          ),
          leading: Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: (alerte ? Palette.corail : couleurIdentite).withAlpha(24),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(
              iconePourCapteur(sensor.type),
              color: alerte ? Palette.corail : couleurIdentite,
            ),
          ),
          title: Text(
            libellePourCapteur(sensor.type),
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 15.5,
              color: Palette.encre,
            ),
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const SizedBox(height: 3),
              Text(
                'Plage normale : ${seuilsCapteurs[sensor.type]?.plage ?? "—"}',
                style: const TextStyle(fontSize: 12, color: Palette.brume),
              ),
              if (mesures.length >= 2) ...<Widget>[
                const SizedBox(height: 8),
                SizedBox(
                  height: 24,
                  child: Sparkline(
                    valeurs: mesures.map((Measurement m) => m.value).toList(),
                    couleur: alerte ? Palette.corail : couleurIdentite,
                    hauteur: 24,
                    avecRemplissage: false,
                  ),
                ),
              ],
            ],
          ),
          trailing: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(
                derniere != null
                    ? '${derniere.value.toStringAsFixed(1)} ${sensor.unit}'
                    : sensor.unit,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: alerte ? Palette.corail : Palette.encre,
                ),
              ),
              const SizedBox(height: 3),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: couleurEtat.withAlpha(24),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  etat == EtatMesure.normale
                      ? 'Normal'
                      : messagePourEtat(sensor.type, etat),
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: couleurEtat,
                  ),
                ),
              ),
            ],
          ),
          onTap: () => Navigator.push(
            context,
            RouteGlissement<void>(
              page: SensorScreen(
                deviceId: device.id,
                sensor: sensor,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Studio de commandes : duree d'arrosage, pompe, LED et historique temps reel.
class _CarteCommandes extends StatefulWidget {
  const _CarteCommandes({required this.device});

  final Device device;

  @override
  State<_CarteCommandes> createState() => _CarteCommandesState();
}

class _CarteCommandesState extends State<_CarteCommandes> {
  bool _envoiEnCours = false;
  int _dureeSecondes = 300;
  bool _ledActive = false;

  /// `true` des que l'utilisateur a bouge l'interrupteur LED (l'etat
  /// affiche suit alors le geste immediatement, sans attendre l'accuse).
  bool _ledTouchee = false;

  /// Etat physique courant (servo / LED) derive du journal des commandes :
  /// la derniere commande non echouee fait foi (journal du plus ancien
  /// au plus recent, donc parcours inverse).
  ({bool robinet, bool led}) _etatActionneurs(List<Command> commandes) {
    bool robinet = false;
    bool led = false;
    bool robinetTrouve = false;
    bool ledTrouve = false;
    for (final Command c in commandes.reversed) {
      if (c.estEchouee) continue;
      if (!robinetTrouve &&
          (c.actuator == 'pump' || c.actuator == 'servo')) {
        robinet = c.action == 'on';
        robinetTrouve = true;
      }
      if (!ledTrouve && c.actuator == 'led') {
        led = c.action == 'on';
        ledTrouve = true;
      }
      if (robinetTrouve && ledTrouve) break;
    }
    return (robinet: robinet, led: led);
  }

  static const List<(int secondes, String label)> _durees =
      <(int, String)>[
    (60, '1 min'),
    (180, '3 min'),
    (300, '5 min'),
    (600, '10 min'),
  ];

  Future<void> _creer({
    required String actuator,
    required String action,
    int? durationSeconds,
  }) async {
    if (_envoiEnCours) return;
    setState(() => _envoiEnCours = true);

    final DevicesProvider provider = context.read<DevicesProvider>();
    final Command? cmd = await provider.creerCommande(
      deviceId: widget.device.id,
      actuator: actuator,
      action: action,
      durationSeconds: durationSeconds,
    );

    if (!mounted) return;
    setState(() => _envoiEnCours = false);
    if (cmd == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            provider.messageErreur ?? 'Impossible d’envoyer la commande',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final DevicesProvider provider = context.watch<DevicesProvider>();
    final List<Command> commandes = provider.commandesDe(widget.device.id);

    // Etat physique courant (servo + LED) et affichage LED optimiste.
    final ({bool robinet, bool led}) etat = _etatActionneurs(commandes);
    final bool ledAffichee = _ledTouchee ? _ledActive : etat.led;

    return Panneau(
      enfant: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  gradient: Palette.ocean,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.water_drop_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Commandes',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Palette.encre,
                      ),
                    ),
                    Text(
                      'Cycle sécurisé avec arrêt automatique',
                      style: TextStyle(fontSize: 12, color: Palette.brume),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // --- Etat physique des actionneurs (servo + LED) ---
          Row(
            children: <Widget>[
              Expanded(
                child: _EtatActionneur(
                  actif: etat.robinet,
                  icone: Icons.water_drop_rounded,
                  libelle: 'Robinet (servo)',
                  sousLibelle: etat.robinet ? 'Ouvert · 180°' : 'Fermé · 0°',
                  couleur: Palette.vert,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _EtatActionneur(
                  actif: ledAffichee,
                  icone: Icons.lightbulb_rounded,
                  libelle: 'LED horticole',
                  sousLibelle: ledAffichee ? 'Allumée' : 'Éteinte',
                  couleur: Palette.ambre,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Selecteur de duree
          Row(
            children: <Widget>[
              const Text(
                'Durée :',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: Palette.brume,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: <Widget>[
                      for (final (int sec, String lbl) in _durees) ...<Widget>[
                        Appui(
                          child: GestureDetector(
                                                    onTap: () => setState(() => _dureeSecondes = sec),
                                                    child: AnimatedContainer(
                                                      duration: const Duration(milliseconds: 180),
                                                      padding: const EdgeInsets.symmetric(
                                                        horizontal: 11,
                                                        vertical: 6,
                                                      ),
                                                      decoration: BoxDecoration(
                                                        color: _dureeSecondes == sec
                                                            ? Palette.vertProfond
                                                            : Palette.sable,
                                                        borderRadius: BorderRadius.circular(999),
                                                      ),
                                                      child: Text(
                                                        lbl,
                                                        style: TextStyle(
                                                          fontSize: 12,
                                                          fontWeight: FontWeight.w700,
                                                          color: _dureeSecondes == sec
                                                              ? Colors.white
                                                              : Palette.encre,
                                                        ),
                                                      ),
                                                    ),
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Boutons d'action pompe
          Row(
            children: <Widget>[
              Expanded(
                flex: 3,
                child: _envoiEnCours
                    ? const SizedBox(
                        height: 48,
                        child: Center(
                          child: CircularProgressIndicator(color: Palette.vert),
                        ),
                      )
                    : Appui(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: Palette.action,
                            borderRadius: BorderRadius.circular(16),
                            boxShadow:
                                ombreGlow(Palette.vert, alpha: 60, flou: 12),
                          ),
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.transparent,
                              shadowColor: Colors.transparent,
                            ),
                            icon:
                                const Icon(Icons.water_drop_rounded, size: 18),
                            label: const Text('Arroser maintenant'),
                            onPressed: () => _creer(
                              actuator: 'pump',
                              action: 'on',
                              durationSeconds: _dureeSecondes,
                            ),
                          ),
                        ),
                      ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: Appui(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.stop_rounded, size: 18),
                    label: const Text('Stopper'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Palette.corail,
                      side: BorderSide(color: Palette.corail.withAlpha(90)),
                    ),
                    onPressed: _envoiEnCours
                        ? null
                        : () => _creer(actuator: 'pump', action: 'off'),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Controle secondaire eclairage LED horticole
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: ledAffichee ? Palette.ambre.withAlpha(18) : Palette.sable,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: ledAffichee
                    ? Palette.ambre.withAlpha(90)
                    : Colors.transparent,
              ),
              boxShadow: ledAffichee
                  ? ombreGlow(Palette.ambre, alpha: 70, flou: 16)
                  : null,
            ),
            child: Row(
              children: <Widget>[
                Icon(
                  Icons.lightbulb_rounded,
                  color: ledAffichee ? Palette.ambre : Palette.brume,
                  size: 20,
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Éclairage LED horticole',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: Palette.encre,
                        ),
                      ),
                      Text(
                        'Appoint lumineux manuel',
                        style: TextStyle(fontSize: 11.5, color: Palette.brume),
                      ),
                    ],
                  ),
                ),
                Switch.adaptive(
                  value: ledAffichee,
                  activeTrackColor: Palette.ambre,
                  onChanged: _envoiEnCours
                      ? null
                      : (bool v) {
                          setState(() {
                            _ledTouchee = true;
                            _ledActive = v;
                          });
                          _creer(
                            actuator: 'led',
                            action: v ? 'on' : 'off',
                            durationSeconds: v ? 600 : null,
                          );
                        },
                ),
              ],
            ),
          ),

          if (commandes.isNotEmpty) ...<Widget>[
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 12),
            const Text(
              'Journal des commandes',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: Palette.encre,
              ),
            ),
            const SizedBox(height: 8),
            for (final Command c in commandes.take(4))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: c.estEnAttente
                        ? Palette.ambre.withAlpha(20)
                        : Palette.sable,
                    borderRadius: BorderRadius.circular(14),
                    border: c.estEnAttente
                        ? Border.all(color: Palette.ambre.withAlpha(80))
                        : null,
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        c.estEnAttente
                            ? Icons.hourglass_top_rounded
                            : c.estExecutee
                                ? Icons.check_circle_rounded
                                : Icons.error_rounded,
                        size: 20,
                        color: c.estEnAttente
                            ? Palette.ambre
                            : c.estExecutee
                                ? Palette.vert
                                : Palette.corail,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              c.actuator == 'pump'
                                  ? (c.action == 'on'
                                      ? 'Pompe — ${((c.durationSeconds ?? 300) / 60).round()} min'
                                      : 'Pompe — Arrêt')
                                  : 'LED — ${c.action}',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: Palette.encre,
                              ),
                            ),
                            Text(
                              c.estEnAttente
                                  ? 'En attente de l’ESP32…'
                                  : c.estExecutee
                                      ? 'Exécutée'
                                      : 'Échec',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: c.estEnAttente
                                    ? const Color(0xFFB45309)
                                    : c.estExecutee
                                        ? Palette.vert
                                        : Palette.corail,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '${c.createdAt.toLocal().hour.toString().padLeft(2, "0")}'
                        ':${c.createdAt.toLocal().minute.toString().padLeft(2, "0")}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Palette.brume,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}


/// Tuile d'etat physique d'un actionneur (servo-robinet ou LED).
///
/// Fond teinte + halo colore quand l'actionneur est actif, neutre sinon.
class _EtatActionneur extends StatelessWidget {
  const _EtatActionneur({
    required this.actif,
    required this.icone,
    required this.libelle,
    required this.sousLibelle,
    required this.couleur,
  });

  final bool actif;
  final IconData icone;
  final String libelle;
  final String sousLibelle;
  final Color couleur;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOutCubic,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: actif ? couleur.withAlpha(18) : Palette.sable,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: actif ? couleur.withAlpha(95) : Palette.encre.withAlpha(12),
        ),
        boxShadow: actif ? ombreGlow(couleur, alpha: 55, flou: 14) : null,
      ),
      child: Row(
        children: <Widget>[
          Icon(
            icone,
            size: 21,
            color: actif ? couleur : Palette.brume,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        libelle,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: actif ? Palette.encre : Palette.brume,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (actif)
                      PastilleRespirante(
                        couleur: couleur,
                        taille: 7,
                        actif: true,
                      ),
                  ],
                ),
                Text(
                  sousLibelle,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: actif ? couleur : Palette.brume,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
