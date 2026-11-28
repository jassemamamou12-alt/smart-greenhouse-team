import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/command.dart';
import '../models/device.dart';
import '../models/measurement.dart';
import '../models/sensor.dart';

/// Etat d'une donnee chargee depuis un serveur (chapitre 16.3).
enum ChargementEtat { initial, enCours, succes, erreur }

/// Etat partage des appareils, de leurs mesures et de leurs commandes.
///
/// Cree une seule fois en haut de l'arbre (main.dart) et lu par le
/// Dashboard, la liste, le detail et les ecrans de capteur.
///
/// Toutes les donnees sont simulees : aucune requete reseau n'est
/// emise par ce provider. Au chapitre 17, seul l'interieur de
/// [charger] et [mesures] sera remplace par de vrais appels HTTP,
/// sans changer un seul ecran.
class DevicesProvider extends ChangeNotifier {
  ChargementEtat _etat = ChargementEtat.initial;
  List<Device> _devices = <Device>[];
  List<Command> _commandes = <Command>[];
  String? _messageErreur;
  int _prochainIdCommande = 100;
  bool _actif = true;

  ChargementEtat get etat => _etat;
  List<Device> get devices => List<Device>.unmodifiable(_devices);
  String? get messageErreur => _messageErreur;

  /// Appareil connu par son identifiant, ou `null` s'il n'existe plus.
  Device? deviceParId(int id) {
    for (final Device d in _devices) {
      if (d.id == id) return d;
    }
    return null;
  }

  int nombreAppareilsActifs() =>
      _devices.where((Device d) => d.isActive).length;

  /// Commandes (tous statuts confondus) d'un appareil, plus recente d'abord.
  List<Command> commandesDe(int deviceId) => List<Command>.unmodifiable(
        _commandes.where((Command c) => c.deviceId == deviceId),
      );

  bool aCommandeEnAttente(int deviceId) => _commandes.any(
        (Command c) => c.deviceId == deviceId && c.estEnAttente,
      );

  /// Simule un appel reseau : remplacera par `GET /api/devices` au chapitre 17.
  Future<void> charger() async {
    _etat = ChargementEtat.enCours;
    _messageErreur = null;
    notifyListeners(); // previent les Consumer : afficher le chargement

    await Future<void>.delayed(const Duration(milliseconds: 600));

    try {
      _devices = _donneesDemo();
      _etat = ChargementEtat.succes;
    } catch (_) {
      _messageErreur = 'Impossible de charger les appareils';
      _etat = ChargementEtat.erreur;
    }
    notifyListeners(); // previent les Consumer : afficher le resultat
  }

  /// Historique simule d'un capteur : 12 points sur 2 heures, 10 min
  /// d'intervalle, valeurs deterministes (graine fixe) pour les tests.
  List<Measurement> mesures(int deviceId, String sensor) {
    final String unite = sensor == 'temperature' ? '°C' : '%';
    final double base = switch (sensor) {
      'temperature' => 21.0,
      'air_humidity' => 58.0,
      'light' => 65.0,
      'soil_moisture' => 46.0,
      _ => 0.0,
    };
    // La serre B est exprimee : son sol est sous le seuil bas (30 %).
    final double offset =
        (deviceId == 2 && sensor == 'soil_moisture') ? -24.0 : 0.0;
    final double amplitude = switch (sensor) {
      'temperature' => 4.0,
      'air_humidity' => 12.0,
      'light' => 30.0,
      'soil_moisture' => 15.0,
      _ => 5.0,
    };

    final Random alea = Random(deviceId * 31 + sensor.length);
    final DateTime maintenant = DateTime.now().toUtc();

    return List<Measurement>.generate(12, (int i) {
      final double valeur =
          base + offset + (alea.nextDouble() - 0.5) * amplitude;
      return Measurement(
        id: i,
        deviceId: deviceId,
        sensor: sensor,
        value: double.parse(valeur.toStringAsFixed(1)),
        unit: unite,
        measuredAt:
            maintenant.subtract(Duration(minutes: (11 - i) * 10)),
      );
    });
  }

  /// Derniere valeur de chaque capteur d'un appareil, pour le Dashboard.
  List<Measurement> dernieresValeurs(int deviceId) {
    final Device? device = deviceParId(deviceId);
    if (device == null) return <Measurement>[];
    return <Measurement>[
      for (final Sensor s in device.sensors)
        mesures(deviceId, s.type).last,
    ];
  }

  /// Cree une commande et simule la confirmation de l'ESP32 apres
  /// quelques secondes (`pending` puis `executed`), comme le ferait
  /// `POST /api/devices/{id}/commands` au chapitre 17.
  Future<Command> creerCommande({
    required int deviceId,
    required String actuator,
    required String action,
    int? durationSeconds,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));

    final Command commande = Command(
      id: _prochainIdCommande++,
      deviceId: deviceId,
      actuator: actuator,
      action: action,
      durationSeconds: durationSeconds,
      status: 'pending',
      createdAt: DateTime.now().toUtc(),
    );
    _commandes = <Command>[commande, ..._commandes];
    notifyListeners();

    // L'ESP32 interroge les commandes en attente toutes les 10 s ;
    // ici on anticipe pour la demonstration.
    if (action == 'on') {
      // L'arrosage demarre : confirmation de l'ESP32 simulee 4 s plus tard.
      Future<void>.delayed(const Duration(seconds: 4), () {
        if (_actif) _confirmer(commande, 'executed');
      });
    } else {
      // Un arret est confirme immediatement.
      _confirmer(commande, 'executed');
    }
    return commande;
  }

  void _confirmer(Command commande, String statut) {
    final int index = _commandes.indexWhere((Command c) => c.id == commande.id);
    if (index == -1) return;
    final Command actuel = _commandes[index];
    if (!actuel.estEnAttente) return; // deja confirmee : on n'ecrase pas
    _commandes = <Command>[
      for (int i = 0; i < _commandes.length; i++)
        i == index
            ? Command(
                id: actuel.id,
                deviceId: actuel.deviceId,
                actuator: actuel.actuator,
                action: actuel.action,
                durationSeconds: actuel.durationSeconds,
                status: statut,
                createdAt: actuel.createdAt,
                executedAt: DateTime.now().toUtc(),
              )
            : _commandes[i],
    ];
    notifyListeners();
  }

  @override
  void dispose() {
    _actif = false;
    super.dispose();
  }

  /// Trois serres de demonstration, cohérentes avec les donnees du
  /// chapitre 11 : Serre A et B actives, Serre C jamais vue.
  List<Device> _donneesDemo() => <Device>[
        Device(
          id: 1,
          name: 'Serre A',
          location: 'Tunnel 1',
          isActive: true,
          lastSeenAt: DateTime.now().toUtc(),
          sensors: const <Sensor>[
            Sensor(id: 1, type: 'temperature', unit: '°C'),
            Sensor(id: 2, type: 'air_humidity', unit: '%'),
            Sensor(id: 3, type: 'light', unit: '%'),
            Sensor(id: 4, type: 'soil_moisture', unit: '%'),
          ],
        ),
        Device(
          id: 2,
          name: 'Serre B',
          location: 'Tunnel 2',
          isActive: true,
          lastSeenAt:
              DateTime.now().toUtc().subtract(const Duration(minutes: 3)),
          sensors: const <Sensor>[
            Sensor(id: 5, type: 'temperature', unit: '°C'),
            Sensor(id: 6, type: 'soil_moisture', unit: '%'),
          ],
        ),
        const Device(
          id: 3,
          name: 'Serre C',
          isActive: false,
        ),
      ];
}
