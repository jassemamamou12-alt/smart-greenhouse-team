import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_greenhouse/main.dart';
import 'package:smart_greenhouse/models/sensor.dart';
import 'package:smart_greenhouse/providers/auth_provider.dart';
import 'package:smart_greenhouse/providers/devices_provider.dart';
import 'package:smart_greenhouse/screens/device_details_screen.dart';
import 'package:smart_greenhouse/screens/login_screen.dart';
import 'package:smart_greenhouse/screens/measurement_screen.dart';
import 'package:smart_greenhouse/screens/sensor_screen.dart';
import 'package:smart_greenhouse/services/api_client.dart';
import 'package:smart_greenhouse/widgets/badge_statut_api.dart';

/// Client factice complet : rejoue les routes reelles de l'API sans
/// aucun appel reseau pendant les tests.
///
/// Fidel au contrat serveur :
///   - `POST /api/login`          -> 200 `{token}` (JWT) ou 401 ;
///   - `GET /api/devices`         -> JSON-LD Hydra `{"member": [...]}`,
///     capteurs embarques dans chaque appareil ;
///   - `GET /api/devices/{id}/measurements?limit=500` -> tableau JSON ;
///   - `POST /api/devices/{id}/commands` -> 201, statut `pending` ;
///   - toute autre route -> 404.
class _FakeApiClient implements ApiClient {
  @override
  String? token;

  /// Routes d'envoi de commandes reellement appelees (assertions).
  final List<String> commandesEnvoyees = <String>[];

  @override
  Future<bool> checkHealth() async => true;

  @override
  Future<Map<String, dynamic>?> getJson(String path) async {
    final ReponseApi reponse = await get(path);
    return reponse.ok ? reponse.corps : null;
  }

  @override
  Future<ReponseApi> get(String path) async {
    final RegExpMatch? mesures =
        RegExp(r'^/api/devices/(\d+)/measurements').firstMatch(path);
    if (mesures != null) {
      return ReponseApi(200, _mesuresDe(int.parse(mesures.group(1)!)));
    }
    if (path == '/api/devices') return ReponseApi(200, _appareils());
    if (path == '/api/commands') {
      return ReponseApi(
        200,
        <String, dynamic>{'member': <dynamic>[], 'totalItems': 0},
      );
    }
    // `/api/sensors` n'est pas appele : les capteurs sont embarques.
    return const ReponseApi(404, null);
  }

  @override
  Future<ReponseApi> post(String path, Map<String, dynamic> corps) async {
    if (path == '/api/login') {
      final bool valide = corps['email'] == _email &&
          corps['password'] == _motDePasse;
      return valide
          ? ReponseApi(200, <String, dynamic>{'token': _jeton()})
          : const ReponseApi(401, null);
    }
    if (RegExp(r'^/api/devices/\d+/commands$').hasMatch(path)) {
      commandesEnvoyees.add(path);
      return ReponseApi(
        201,
        <String, dynamic>{
          'id': 42,
          'deviceId': 1,
          'actuator': corps['actuator'] as String? ?? 'pump',
          'action': corps['action'] as String? ?? 'on',
          'durationSeconds': corps['durationSeconds'],
          'status': 'pending',
          'createdAt': DateTime.now().toUtc().toIso8601String(),
          'executedAt': null,
        },
      );
    }
    return const ReponseApi(404, null);
  }

  @override
  void dispose() {}

  /// JWT factice dont le payload decode contient `username` / `id`.
  static String _jeton() {
    final String payload = base64Url.encode(
      utf8.encode('{"username":"amel@example.com","id":1}'),
    );
    return 'header.$payload.signature';
  }

  /// Trois serres : A et B actives, C inactive (2 actifs sur 3).
  static Map<String, dynamic> _appareils() => <String, dynamic>{
        '@context': <String, dynamic>{
          '@vocab': 'https://smart-greenhouse-api-em2b.onrender.com/api/',
        },
        'member': <dynamic>[
          <String, dynamic>{
            '@id': '/api/devices/1',
            'id': 1,
            'name': 'Serre A',
            'location': 'Tunnel 1',
            'isActive': true,
            'lastSeenAt': '2026-12-04T08:00:00+00:00',
            'sensors': <dynamic>[
              <String, dynamic>{'id': 1, 'type': 'temperature', 'unit': '°C'},
              <String, dynamic>{'id': 2, 'type': 'air_humidity', 'unit': '%'},
              <String, dynamic>{'id': 3, 'type': 'light', 'unit': '%'},
              <String, dynamic>{
                'id': 4,
                'type': 'soil_moisture',
                'unit': '%'
              },
            ],
          },
          <String, dynamic>{
            '@id': '/api/devices/2',
            'id': 2,
            'name': 'Serre B',
            'location': 'Tunnel 2',
            'isActive': true,
            'lastSeenAt': '2026-12-04T07:30:00+00:00',
            'sensors': <dynamic>[
              <String, dynamic>{'id': 5, 'type': 'temperature', 'unit': '°C'},
            ],
          },
          <String, dynamic>{
            '@id': '/api/devices/3',
            'id': 3,
            'name': 'Serre C',
            'location': 'Serre nord',
            'isActive': false,
            'lastSeenAt': null,
            'sensors': <dynamic>[],
          },
        ],
        'totalItems': 3,
      };

  /// 12 mesures de temperature pour la Serre A (historique + dashboard).
  static List<dynamic> _mesuresDe(int deviceId) {
    if (deviceId != 1) return <dynamic>[];
    final DateTime base = DateTime.now().toUtc();
    return <dynamic>[
      for (int i = 0; i < 12; i++)
        <String, dynamic>{
          'id': 100 + i,
          'deviceId': 1,
          'sensor': 'temperature',
          'value': 20.0 + i * 0.5,
          'unit': '°C',
          'measuredAt':
              base.subtract(Duration(minutes: 11 - i)).toIso8601String(),
        },
    ];
  }
}

const String _email = 'amel@example.com';
const String _motDePasse = 'serre2026';

Future<void> _pump(WidgetTester tester, {ApiClient? api}) async {
  // Ecran volontairement grand : le ListView du Dashboard construit
  // uniquement les items visibles, on veut tous les voir en test.
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    SmartGreenhouseApp(apiClient: api ?? _FakeApiClient()),
  );
}

/// Connecte l'application jusqu'au Dashboard, donnees de demo chargees.
Future<void> _connecter(WidgetTester tester, {ApiClient? api}) async {
  await _pump(tester, api: api);
  await tester.enterText(find.byType(TextFormField).first, _email);
  await tester.enterText(find.byType(TextFormField).last, _motDePasse);
  await tester.tap(find.text('Se connecter'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('l’ecran de connexion affiche le formulaire et son titre',
      (WidgetTester tester) async {
    await _pump(tester);

    expect(find.text('Smart Greenhouse'), findsOneWidget);
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('Se connecter'), findsOneWidget);
  });

  testWidgets('un champ invalide bloque la connexion',
      (WidgetTester tester) async {
    await _pump(tester);
    await tester.enterText(find.byType(TextFormField).first, 'pas-un-email');
    await tester.tap(find.text('Se connecter'));
    await tester.pump();

    expect(find.text('E-mail invalide'), findsOneWidget);
    expect(find.text('Tableau de bord'), findsNothing);
  });

  testWidgets('mauvais mot de passe : message clair, pas de navigation',
      (WidgetTester tester) async {
    await _pump(tester);
    await tester.enterText(find.byType(TextFormField).first, _email);
    await tester.enterText(find.byType(TextFormField).last, 'mauvais-mdp');
    await tester.tap(find.text('Se connecter'));
    await tester.pumpAndSettle();

    expect(find.text('Identifiants invalides'), findsOneWidget);
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('connexion reussie : Dashboard avec les serres de démo',
      (WidgetTester tester) async {
    await _connecter(tester);

    expect(find.text('Tableau de bord'), findsOneWidget);
    expect(find.text('3 appareil(s)'), findsOneWidget);
    expect(find.text('2 actif(s)'), findsOneWidget);
    expect(find.text('Serre A'), findsWidgets);
    expect(find.text('Serre B'), findsWidgets);
    expect(find.text('Serre C'), findsOneWidget);
    // Badge d'etat de l'API, recupere du squelette initial.
    expect(find.byType(StatusBadge), findsOneWidget);
    expect(find.text('API en ligne'), findsOneWidget);
  });

  testWidgets('parcours complet : liste → detail → capteur → historique',
      (WidgetTester tester) async {
    await _connecter(tester);

    // 3. Liste des appareils.
    await tester.tap(find.text('3 appareil(s)'));
    await tester.pumpAndSettle();
    expect(find.text('Mes appareils'), findsOneWidget);

    // 4. Detail de la Serre A : emplacement et 4 capteurs listes.
    await tester.tap(find.text('Serre A').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('Tunnel 1'), findsWidgets);
    expect(find.text('Capteurs'), findsOneWidget);

    // 5. Ecran du capteur temperature (ListTile pour eviter le
    //    libelle identique affiche sur le Dashboard).
    await tester.tap(find.widgetWithText(ListTile, 'Température'));
    await tester.pumpAndSettle();
    expect(find.byType(SensorScreen), findsOneWidget);
    expect(find.text('Dernière valeur reçue'), findsOneWidget);

    // 6. Historique : 12 mesures, plus recente en premier.
    await tester.tap(find.text('Voir l’historique'));
    await tester.pumpAndSettle();
    expect(find.byType(MeasurementScreen), findsOneWidget);
    expect(find.text('Historique — Température'), findsOneWidget);
  });

  testWidgets('creation d’une commande d’arrosage : statut pending',
      (WidgetTester tester) async {
    final _FakeApiClient api = _FakeApiClient();
    await _connecter(tester, api: api);

    await tester.tap(find.text('Serre A').first);
    await tester.pumpAndSettle();
    expect(find.byType(DeviceDetailsScreen), findsOneWidget);

    await tester.tap(find.text('Arroser maintenant'));
    await tester.pumpAndSettle();

    // POST reel vers l'API : la commande creee reste "pending" tant
    // que l'ESP32 ne l'a pas confirmee (aucune fausse confirmation
    // simulee : c'est le firmware qui pilote le cycle de vie).
    expect(api.commandesEnvoyees, contains('/api/devices/1/commands'));
    expect(find.text('En attente de l’ESP32…'), findsOneWidget);
    expect(find.text('Exécutée'), findsNothing);
  });

  testWidgets('deconnexion : retour a la connexion, pile videe',
      (WidgetTester tester) async {
    await _connecter(tester);

    await tester.tap(find.byTooltip('Réglages'));
    await tester.pumpAndSettle();
    expect(find.text('Réglages'), findsOneWidget);
    expect(find.text(_email), findsOneWidget);

    await tester.tap(find.text('Se déconnecter'));
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('Tableau de bord'), findsNothing);
  });

  test('le model Sensor construit ses champs depuis le JSON', () {
    final Sensor s = Sensor.fromJson(
      <String, dynamic>{'id': 7, 'type': 'light', 'unit': '%'},
    );

    expect(s.id, 7);
    expect(s.type, 'light');
    expect(s.unit, '%');
    expect(s.toJson()['type'], 'light');
  });

  // Tests sans widget : client factice injecte, aucun appel reseau.
  test('DevicesProvider expose les compteurs du Dashboard', () async {
    final _FakeApiClient api = _FakeApiClient();
    final DevicesProvider provider = DevicesProvider(api: api);
    await provider.charger();

    expect(provider.etat, ChargementEtat.succes);
    expect(provider.devices, hasLength(3));
    expect(provider.nombreAppareilsActifs(), 2);
    expect(provider.deviceParId(1)?.name, 'Serre A');
    expect(provider.deviceParId(1)?.sensors, hasLength(4));
    expect(provider.deviceParId(99), isNull);
    expect(provider.mesures(1, 'temperature'), hasLength(12));
    provider.dispose();
  });

  test('AuthProvider rejette un mauvais mot de passe', () async {
    final _FakeApiClient api = _FakeApiClient();
    final AuthProvider auth = AuthProvider(api: api);

    final bool ok = await auth.connecter(
      email: _email,
      motDePasse: 'faux',
    );

    expect(ok, isFalse);
    expect(auth.estConnecte, isFalse);
    expect(auth.messageErreur, 'Identifiants invalides');
    expect(api.token, isNull);
    auth.dispose();
  });

  test('AuthProvider pose le jeton JWT apres un login valide', () async {
    final _FakeApiClient api = _FakeApiClient();
    final AuthProvider auth = AuthProvider(api: api);

    final bool ok = await auth.connecter(
      email: _email,
      motDePasse: _motDePasse,
    );

    expect(ok, isTrue);
    expect(auth.estConnecte, isTrue);
    expect(api.token, isNotNull);
    expect(auth.utilisateur?.email, _email);
    expect(auth.messageErreur, isNull);
    auth.dispose();
  });
}
