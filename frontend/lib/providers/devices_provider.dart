import 'package:flutter/foundation.dart';

import '../models/command.dart';
import '../models/device.dart';
import '../models/measurement.dart';
import '../models/sensor.dart';
import '../services/api_client.dart';

/// Etat d'une donnee chargee depuis un serveur (chapitre 16.3).
enum ChargementEtat { initial, enCours, succes, erreur }

/// Etat partage des appareils, de leurs mesures et de leurs commandes.
///
/// Cree une seule fois en haut de l'arbre (main.dart) et lu par le
/// Dashboard, la liste, le detail et les ecrans de capteur.
///
/// Toutes les donnees proviennent de l'API reelle :
///   - `GET /api/devices`                     -> serres (JSON-LD Hydra) ;
///   - `GET /api/sensors`                     -> capteurs, groupes par serre ;
///   - `GET /api/devices/{id}/measurements`   -> historique (tableau JSON) ;
///   - `GET /api/commands`                    -> statuts des commandes ;
///   - `POST /api/devices/{id}/commands`      -> creation d'une commande.
class DevicesProvider extends ChangeNotifier {
  DevicesProvider({ApiClient? api})
      : _api = api ?? ApiClient(),
        _proprietaire = api == null;

  final ApiClient _api;

  /// `true` si le client a ete cree ici (et doit donc etre libere).
  final bool _proprietaire;

  ChargementEtat _etat = ChargementEtat.initial;
  List<Device> _devices = <Device>[];
  List<Command> _commandes = <Command>[];

  /// Historique par identifiant d'appareil, du plus ancien au plus recent.
  final Map<int, List<Measurement>> _mesures = <int, List<Measurement>>{};

  String? _messageErreur;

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

  /// Charge depuis l'API les serres, leurs capteurs, leur historique
  /// de mesures et l'etat des commandes.
  Future<void> charger() async {
    _etat = ChargementEtat.enCours;
    _messageErreur = null;
    notifyListeners(); // previent les Consumer : afficher le chargement

    try {
      // 1. Serres de l'utilisateur (JSON-LD : {"member": [...]}).
      final ReponseApi reponseAppareils = await _api.get('/api/devices');
      if (reponseAppareils.statusCode == 401) {
        throw const _SessionExpiree();
      }
      if (!reponseAppareils.ok) {
        throw Exception('HTTP ${reponseAppareils.statusCode}');
      }
      final List<dynamic> membres = _membres(reponseAppareils);

      // 2. Capteurs : groupes par appareil (la relation est un IRI
      //    `/api/devices/{id}` ou un objet embarque selon le contexte).
      final ReponseApi reponseCapteurs = await _api.get('/api/sensors');
      final Map<int, List<Sensor>> capteursParAppareil =
          reponseCapteurs.ok ? _groupesCapteurs(reponseCapteurs) : {};

      final List<Device> appareils = <Device>[
        for (final dynamic m in membres)
          if (m is Map<String, dynamic>)
            _deviceDepuisJson(m, capteursParAppareil),
      ];

      // 3. Historique de chaque serre en parallele : route custom
      //    qui renvoie un tableau JSON exactement compatible avec
      //    `Measurement.fromJson` (deviceId + type de capteur inclus).
      final List<ReponseApi> reponsesMesures =
          await Future.wait<ReponseApi>(<Future<ReponseApi>>[
        for (final Device d in appareils)
          _api.get('/api/devices/${d.id}/measurements?limit=500'),
      ]);
      _mesures.clear();
      for (int i = 0; i < appareils.length; i++) {
        final ReponseApi reponse = reponsesMesures[i];
        if (!reponse.ok || reponse.liste == null) continue;
        final List<Measurement> liste = <Measurement>[];
        for (final dynamic m in reponse.liste!) {
          if (m is! Map<String, dynamic>) continue;
          try {
            liste.add(Measurement.fromJson(m));
          } catch (_) {
            // Entree mal formee : on prefere l'ignorer a un plantage.
          }
        }
        // L'API renvoie du plus recent au plus ancien : on inverse
        // pour que `.last` soit la valeur la plus recente.
        liste.sort((Measurement a, Measurement b) =>
            a.measuredAt.compareTo(b.measuredAt));
        _mesures[appareils[i].id] = liste;
      }

      // 4. Commandes : statuts recus de l'ESP32, limitees aux
      //    serres de l'utilisateur.
      final ReponseApi reponseCommandes = await _api.get('/api/commands');
      if (reponseCommandes.ok) {
        final Set<int> ids = appareils.map((Device d) => d.id).toSet();
        final List<Command> chargees = <Command>[];
        for (final dynamic c in _membres(reponseCommandes)) {
          if (c is! Map<String, dynamic>) continue;
          final Command commande = _commandeDepuisJson(c);
          if (ids.contains(commande.deviceId)) chargees.add(commande);
        }
        // Tri : plus recente d'abord (l'API renvoie deja du recent
        // au ancien, on garantit l'ordre quoi qu'il arrive).
        chargees.sort((Command a, Command b) =>
            b.createdAt.compareTo(a.createdAt));
        _commandes = chargees;
      }

      _devices = appareils;
      _etat = ChargementEtat.succes;
    } on _SessionExpiree {
      _messageErreur = 'Session expirée — reconnectez-vous';
      _etat = ChargementEtat.erreur;
    } catch (_) {
      _messageErreur = 'Impossible de charger les appareils';
      _etat = ChargementEtat.erreur;
    }
    notifyListeners(); // previent les Consumer : afficher le resultat
  }

  /// Historique d'un capteur d'une serre, du plus ancien au plus recent.
  List<Measurement> mesures(int deviceId, String sensor) {
    final List<Measurement> liste = _mesures[deviceId] ?? <Measurement>[];
    return <Measurement>[
      for (final Measurement m in liste)
        if (m.sensor == sensor) m,
    ];
  }

  /// Derniere valeur de chaque capteur d'un appareil, pour le Dashboard.
  List<Measurement> dernieresValeurs(int deviceId) {
    final Device? device = deviceParId(deviceId);
    if (device == null) return <Measurement>[];
    return <Measurement>[
      for (final Sensor s in device.sensors)
        if (mesures(deviceId, s.type).isNotEmpty) mesures(deviceId, s.type).last,
    ];
  }

  /// Cree une commande reelle via `POST /api/devices/{id}/commands`.
  ///
  /// Renvoie `null` si l'API a refuse (hors ligne, session expiree...) :
  /// [messageErreur] detaille alors l'echec.
  Future<Command?> creerCommande({
    required int deviceId,
    required String actuator,
    required String action,
    int? durationSeconds,
  }) async {
    final ReponseApi reponse = await _api.post(
      '/api/devices/$deviceId/commands',
      <String, dynamic>{
        'actuator': actuator,
        'action': action,
        'durationSeconds': ?durationSeconds,
      },
    );

    final Map<String, dynamic>? corps = reponse.corps;
    if (reponse.statusCode != 201 || corps == null) {
      _messageErreur = reponse.statusCode == 401
          ? 'Session expirée — reconnectez-vous'
          : 'Envoi impossible — vérifiez la connexion';
      notifyListeners();
      return null;
    }

    final Command commande = Command.fromJson(corps);
    _commandes = <Command>[
      commande,
      for (final Command c in _commandes)
        if (c.id != commande.id) c,
    ];
    _messageErreur = null;
    notifyListeners();
    return commande;
  }

  @override
  void dispose() {
    if (_proprietaire) _api.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------------
  // Parsing des reponses API.
  // ------------------------------------------------------------------

  /// Membres d'une collection JSON-LD (`{"member": [...]}`), ou vide.
  static List<dynamic> _membres(ReponseApi reponse) =>
      reponse.corps?['member'] is List<dynamic>
          ? reponse.corps!['member'] as List<dynamic>
          : <dynamic>[];

  /// Identifiant d'appareil depuis une relation : IRI string
  /// `/api/devices/3` ou objet embarque `{"id": 3}`.
  static int? _deviceIdDepuis(dynamic relation) {
    if (relation is String) {
      final RegExpMatch? m = RegExp(r'/(\d+)$').firstMatch(relation);
      return m == null ? null : int.tryParse(m.group(1)!);
    }
    if (relation is Map<String, dynamic> && relation['id'] is num) {
      return (relation['id'] as num).toInt();
    }
    return null;
  }

  static Device _deviceDepuisJson(
    Map<String, dynamic> json,
    Map<int, List<Sensor>> capteursParAppareil,
  ) {
    final int id = (json['id'] as num?)?.toInt() ??
        _deviceIdDepuis(json['@id']) ??
        0;
    return Device(
      id: id,
      name: json['name'] as String? ?? 'Serre $id',
      location: json['location'] as String?,
      isActive: json['isActive'] as bool? ?? false,
      lastSeenAt: json['lastSeenAt'] is String
          ? DateTime.tryParse(json['lastSeenAt'] as String)
          : null,
      // Priorite aux capteurs embarques dans GET /api/devices
      // (relation exposee par le groupe `device:read`) ; repli sur
      // GET /api/sensors si l'API les expose separement.
      sensors: _capteursEmbourses(json) ??
          capteursParAppareil[id] ??
          <Sensor>[],
    );
  }

  /// Capteurs embarques dans l'appareil, ou `null` si absents.
  ///
  /// Accepte la forme Hydrate (`{"id": ..., "type": ..., ...}`) ; une
  /// liste vide ou illisible rend `null` pour declencher le repli.
  static List<Sensor>? _capteursEmbourses(Map<String, dynamic> json) {
    final dynamic brut = json['sensors'];
    if (brut is! List<dynamic>) return null;
    final List<Sensor> capteurs = <Sensor>[];
    for (final dynamic s in brut) {
      if (s is! Map<String, dynamic>) continue;
      final dynamic id = s['id'];
      final dynamic type = s['type'];
      final dynamic unit = s['unit'];
      if (id is! num || type is! String || unit is! String) continue;
      capteurs.add(Sensor(id: id.toInt(), type: type, unit: unit));
    }
    return capteurs.isEmpty ? null : capteurs;
  }

  /// Capteurs regroupes par identifiant d'appareil.
  static Map<int, List<Sensor>> _groupesCapteurs(ReponseApi reponse) {
    final Map<int, List<Sensor>> resultat = <int, List<Sensor>>{};
    for (final dynamic m in _membres(reponse)) {
      if (m is! Map<String, dynamic>) continue;
      final int? deviceId = _deviceIdDepuis(m['device']);
      final dynamic id = m['id'];
      final dynamic type = m['type'];
      final dynamic unit = m['unit'];
      if (deviceId == null || id is! num || type is! String || unit is! String) {
        continue;
      }
      resultat.putIfAbsent(deviceId, () => <Sensor>[]).add(
            Sensor(id: id.toInt(), type: type, unit: unit),
          );
    }
    return resultat;
  }

  static Command _commandeDepuisJson(Map<String, dynamic> json) {
    return Command(
      id: (json['id'] as num?)?.toInt() ?? 0,
      // GET /api/commands : relation `device` (IRI ou objet embarque) ;
      // POST /api/devices/{id}/commands : champ scalaire `deviceId`.
      deviceId: _deviceIdDepuis(json['device']) ??
          (json['deviceId'] as num?)?.toInt() ??
          0,
      actuator: json['actuator'] as String? ?? '',
      action: json['action'] as String? ?? '',
      durationSeconds: (json['durationSeconds'] as num?)?.toInt(),
      status: json['status'] as String? ?? 'pending',
      createdAt: json['createdAt'] is String
          ? DateTime.tryParse(json['createdAt'] as String) ?? DateTime.now()
          : DateTime.now(),
      executedAt: json['executedAt'] is String
          ? DateTime.tryParse(json['executedAt'] as String)
          : null,
    );
  }
}

/// Signale un jeton JWT refuse (401) : message dedie a l'utilisateur.
class _SessionExpiree implements Exception {
  const _SessionExpiree();
}
