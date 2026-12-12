import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/command.dart';
import '../models/device.dart';
import '../models/measurement.dart';
import '../models/sensor.dart';
import '../services/api_client.dart';

/// Etat d'une donnee chargee depuis un serveur.
enum ChargementEtat { initial, enCours, succes, erreur }

/// Etat partage des appareils, de leurs mesures et de leurs commandes.
///
/// Toutes les donnees proviennent de l'API reelle :
///   - `GET /api/devices`                   -> serres (JSON-LD Hydra) ;
///   - `GET /api/sensors`                   -> capteurs, groupes par serre ;
///   - `GET /api/devices/{id}/measurements` -> historique (tableau JSON) ;
///   - `GET /api/commands`                  -> statuts des commandes ;
///   - `POST /api/devices/{id}/commands`    -> creation d'une commande.
class DevicesProvider extends ChangeNotifier {
  DevicesProvider({ApiClient? api})
      : _api = api ?? ApiClient(),
        _proprietaire = api == null;

  final ApiClient _api;
  final bool _proprietaire;

  ChargementEtat _etat = ChargementEtat.initial;
  List<Device> _devices = <Device>[];
  List<Command> _commandes = <Command>[];
  final Map<int, List<Measurement>> _mesures = <int, List<Measurement>>{};
  String? _messageErreur;
  bool _rafraichissementEnCours = false;

  /// Timer du polling temps reel (voir [demarrerPolling]).
  Timer? _polling;
  int _ticksPolling = 0;

  ChargementEtat get etat => _etat;
  List<Device> get devices => List<Device>.unmodifiable(_devices);
  String? get messageErreur => _messageErreur;

  Device? deviceParId(int id) {
    for (final Device d in _devices) {
      if (d.id == id) return d;
    }
    return null;
  }

  int nombreAppareilsActifs() =>
      _devices.where((Device d) => d.enLigne).length;

  List<Command> commandesDe(int deviceId) => List<Command>.unmodifiable(
        _commandes.where((Command c) => c.deviceId == deviceId),
      );

  bool aCommandeEnAttente(int deviceId) => _commandes.any(
        (Command c) => c.deviceId == deviceId && c.estEnAttente,
      );

  /// Charge depuis l'API les serres, capteurs, mesures et commandes.
  Future<void> charger() async {
    _etat = ChargementEtat.enCours;
    _messageErreur = null;
    notifyListeners();
    await _synchroniser(signalerErreur: true);
    // Polling temps reel global : demarre des la premiere tentative et
    // reessaie silencieusement (~14 s) meme apres un echec (cold start
    // Render, coupure reseau) pour auto-remonter l'ecran d'erreur.
    demarrerPolling();
  }

  /// Rafraichit silencieusement les donnees en arriere-plan sans
  /// remplacer l'ecran par un spinner (ideal pour le polling live).
  Future<void> rafraichirSilencieusement() async {
    if (_rafraichissementEnCours || _etat == ChargementEtat.enCours) return;
    await _synchroniser(signalerErreur: false);
  }

  /// Polling temps reel global, actif quel que soit l'ecran affiche.
  ///
  /// Cadence adaptative toutes les [periode] :
  ///   - **2 s** tant qu'une commande est en attente : le passage
  ///     `pending` -> `executed` s'affiche dans les 2 s qui suivent le
  ///     PATCH de l'ESP32 ;
  ///   - **~14 s** sinon (nouvelles mesures, `lastSeenAt`, statut en
  ///     ligne des serres, auto-reapres du badge).
  void demarrerPolling({Duration periode = const Duration(seconds: 2)}) {
    if (_polling != null) return;
    _polling = Timer.periodic(periode, (_) => _tickPolling());
  }

  /// Arrete le polling (deconnexion, session expiree, dispose).
  void arreterPolling() {
    _polling?.cancel();
    _polling = null;
    _ticksPolling = 0;
  }

  Future<void> _tickPolling() async {
    _ticksPolling++;
    if (_etat == ChargementEtat.initial || _etat == ChargementEtat.enCours) {
      return;
    }
    final bool enAttente = _commandes.any((Command c) => c.estEnAttente);
    if (enAttente) {
      await _rafraichirCommandes();
    } else if (_ticksPolling % 7 == 0) {
      // Toutes les ~14 s : mesures + derniere connexion + statut.
      await rafraichirSilencieusement();
    }
  }

  /// Rafraichit uniquement les commandes (requete legere) : permet un
  /// retour rapide « en attente -> executee » sans recharger les mesures.
  Future<void> _rafraichirCommandes() async {
    if (_rafraichissementEnCours) return;
    _rafraichissementEnCours = true;
    try {
      final ReponseApi reponse = await _api.get('/api/commands');
      if (reponse.statusCode == 401) {
        arreterPolling();
        return;
      }
      final List<Command>? chargees = _commandesValides(
        reponse,
        _devices.map((Device d) => d.id).toSet(),
      );
      if (chargees == null || _commandesIdentiques(chargees, _commandes)) {
        return;
      }
      _commandes = chargees;
      notifyListeners();
    } catch (_) {
      // Erreur reseau silencieuse : le prochain tick reessaiera.
    } finally {
      _rafraichissementEnCours = false;
    }
  }

  Future<void> _synchroniser({required bool signalerErreur}) async {
    _rafraichissementEnCours = true;
    try {
      final ReponseApi reponseAppareils = await _api.get('/api/devices');
      if (reponseAppareils.statusCode == 401) {
        throw const _SessionExpiree();
      }
      if (!reponseAppareils.ok) {
        throw Exception('HTTP ${reponseAppareils.statusCode}');
      }
      final List<dynamic> membres = _membres(reponseAppareils);

      final ReponseApi reponseCapteurs = await _api.get('/api/sensors');
      final Map<int, List<Sensor>> capteursParAppareil =
          reponseCapteurs.ok ? _groupesCapteurs(reponseCapteurs) : <int, List<Sensor>>{};

      final List<Device> appareils = <Device>[
        for (final dynamic m in membres)
          if (m is Map<String, dynamic>)
            _deviceDepuisJson(m, capteursParAppareil),
      ];

      final List<ReponseApi> reponsesMesures =
          await Future.wait<ReponseApi>(<Future<ReponseApi>>[
        for (final Device d in appareils)
          _api.get('/api/devices/${d.id}/measurements?limit=500'),
      ]);
      _mesures.clear();
      for (int i = 0; i < appareils.length; i++) {
        final ReponseApi reponse = reponsesMesures[i];
        if (!reponse.ok) continue;
        final List<dynamic>? brutListe =
            reponse.liste ?? (reponse.corps?['member'] as List<dynamic>?);
        if (brutListe == null) continue;
        final List<Measurement> liste = <Measurement>[];
        for (final dynamic m in brutListe) {
          if (m is! Map<String, dynamic>) continue;
          try {
            liste.add(Measurement.fromJson(m));
          } catch (_) {
            // Entree mal formee ignoree.
          }
        }
        liste.sort(
          (Measurement a, Measurement b) => a.measuredAt.compareTo(b.measuredAt),
        );
        _mesures[appareils[i].id] = liste;
      }

      final ReponseApi reponseCommandes = await _api.get('/api/commands');
      final List<Command>? chargees = _commandesValides(
        reponseCommandes,
        appareils.map((Device d) => d.id).toSet(),
      );
      if (chargees != null) _commandes = chargees;

      _devices = appareils;
      _etat = ChargementEtat.succes;
      _messageErreur = null;
    } on _SessionExpiree {
      if (signalerErreur) {
        _messageErreur = 'Session expirée — reconnectez-vous';
        _etat = ChargementEtat.erreur;
      } else {
        // Session expiree pendant un poll silencieux : on arrete le
        // polling (il sera relance au prochain chargement reussi).
        arreterPolling();
      }
    } catch (_) {
      if (signalerErreur) {
        _messageErreur = 'Impossible de charger les appareils';
        _etat = ChargementEtat.erreur;
      }
    } finally {
      _rafraichissementEnCours = false;
    }
    notifyListeners();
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
        if (mesures(deviceId, s.type).isNotEmpty)
          mesures(deviceId, s.type).last,
    ];
  }

  /// Cree une commande reelle via `POST /api/devices/{id}/commands`.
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
    arreterPolling();
    if (_proprietaire) _api.dispose();
    super.dispose();
  }

  /// Analyse la reponse `GET /api/commands` : `null` si elle est invalide
  /// (on conserve alors l'existant), sinon la triee du plus recent au
  /// plus ancien, filtree sur les appareils connus.
  static List<Command>? _commandesValides(ReponseApi reponse, Set<int> ids) {
    if (!reponse.ok) return null;
    final List<Command> chargees = <Command>[];
    for (final dynamic c in _membres(reponse)) {
      if (c is! Map<String, dynamic>) continue;
      final Command commande = _commandeDepuisJson(c);
      if (ids.contains(commande.deviceId)) chargees.add(commande);
    }
    chargees.sort(
      (Command a, Command b) => b.createdAt.compareTo(a.createdAt),
    );
    return chargees;
  }

  /// Comparaison `id` + `statut` : evite un `notifyListeners()` inutile
  /// a chaque tick de polling sans changement.
  static bool _commandesIdentiques(List<Command> a, List<Command> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i].id != b[i].id || a[i].status != b[i].status) return false;
    }
    return true;
  }

  static List<dynamic> _membres(ReponseApi reponse) {
    if (reponse.corps?['member'] is List<dynamic>) {
      return reponse.corps!['member'] as List<dynamic>;
    }
    if (reponse.corps?['hydra:member'] is List<dynamic>) {
      return reponse.corps!['hydra:member'] as List<dynamic>;
    }
    if (reponse.liste != null) {
      return reponse.liste!;
    }
    return <dynamic>[];
  }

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
      sensors: _capteursEmbourses(json) ??
          capteursParAppareil[id] ??
          <Sensor>[],
    );
  }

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

class _SessionExpiree implements Exception {
  const _SessionExpiree();
}
