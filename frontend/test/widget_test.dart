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

/// Equivalent borne de `pumpAndSettle`.
///
/// Les animations en boucle introduites dans l'UI (pastille API qui pulse,
/// squelettes de chargement qui scintillent) empechent `pumpAndSettle` de se
/// stabiliser : on pousse donc un nombre fixe de frames, ce qui laisse aussi
/// le temps aux futures (login, chargement) de se resoudre.
Future<void> _stabiliser(WidgetTester tester) async {
  for (int i = 0; i < 15; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Client factice complet : rejoue les routes reelles de l'API sans
/// aucun appel reseau pendant les tests.
class _FakeApiClient implements ApiClient {
  @override
  String? token;

  final List<String> commandesEnvoyees = <String>[];

  /// Commandes creees via POST, rejouees par GET /api/commands comme le
  /// fait la vraie API (sinon un poll effacerait le statut « pending »).
  final List<Map<String, dynamic>> commandesCreees = <Map<String, dynamic>>[];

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
        <String, dynamic>{
          'member': <dynamic>[
            for (final Map<String, dynamic> c in commandesCreees)
              <String, dynamic>{...c},
          ],
          'totalItems': commandesCreees.length,
        },
      );
    }
    return const ReponseApi(404, null);
  }

  @override
  Future<ReponseApi> post(String path, Map<String, dynamic> corps) async {
    if (path == '/api/login') {
      final bool valide =
          corps['email'] == _email && corps['password'] == _motDePasse;
      return valide
          ? ReponseApi(200, <String, dynamic>{'token': _jeton()})
          : const ReponseApi(401, null);
    }
    if (RegExp(r'^/api/devices/\d+/commands$').hasMatch(path)) {
      commandesEnvoyees.add(path);
      final Map<String, dynamic> commande = <String, dynamic>{
        'id': 42 + commandesCreees.length,
        'deviceId': 1,
        'actuator': corps['actuator'] as String? ?? 'pump',
        'action': corps['action'] as String? ?? 'on',
        'durationSeconds': corps['durationSeconds'],
        'status': 'pending',
        'createdAt': DateTime.now().toUtc().toIso8601String(),
        'executedAt': null,
      };
      commandesCreees.add(commande);
      return ReponseApi(201, <String, dynamic>{...commande});
    }
    return const ReponseApi(404, null);
  }

  @override
  void dispose() {}

  static String _jeton() {
    final String payload = base64Url.encode(
      utf8.encode('{"username":"amel@example.com","id":1}'),
    );
    return 'header.$payload.signature';
  }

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
                'unit': '%',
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

Future<void> _pump(
  WidgetTester tester, {
  ApiClient? api,
  bool intro = false,
}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    SmartGreenhouseApp(
      apiClient: api ?? _FakeApiClient(),
      // L'ecran d'entree est purement visuel : on va directement au login.
      introActivee: intro,
    ),
  );
}

Future<void> _connecter(WidgetTester tester, {ApiClient? api}) async {
  await _pump(tester, api: api);
  await tester.enterText(find.byType(TextFormField).first, _email);
  await tester.enterText(find.byType(TextFormField).last, _motDePasse);
  await tester.tap(find.text('Se connecter'));
  await _stabiliser(tester);
}

void main() {
  testWidgets('l’ecran de connexion affiche le formulaire et son titre',
      (WidgetTester tester) async {
    await _pump(tester);

    expect(find.text('Smart Greenhouse'), findsOneWidget);
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('Se connecter'), findsOneWidget);
  });

  testWidgets('ecran d’entree : presentation puis acces a la connexion',
      (WidgetTester tester) async {
    await _pump(tester, intro: true);
    // Splash (2 s) + cascade de presentation (~2,9 s) : on laisse le
    // temps a toute la sequence de se derouler avant d'asserter.
    await _stabiliser(tester);
    await _stabiliser(tester);

    expect(find.text('Smart Greenhouse'), findsOneWidget);
    expect(find.text('Temps réel'), findsOneWidget);
    expect(find.text('Commencer'), findsOneWidget);
    expect(find.byType(LoginScreen), findsNothing);

    await tester.tap(find.text('Commencer'));
    await _stabiliser(tester);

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
    await _stabiliser(tester);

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
    expect(find.byType(StatusBadge), findsOneWidget);
    expect(find.text('API en ligne'), findsOneWidget);
  });

  testWidgets('parcours complet : liste → detail → capteur → historique',
      (WidgetTester tester) async {
    await _connecter(tester);

    await tester.tap(find.text('3 appareil(s)'));
    await _stabiliser(tester);
    expect(find.text('Mes appareils'), findsOneWidget);

    await tester.tap(find.text('Serre A').first);
    await _stabiliser(tester);
    expect(find.textContaining('Tunnel 1'), findsWidgets);
    expect(find.text('Capteurs'), findsOneWidget);

    await tester.tap(find.widgetWithText(ListTile, 'Température'));
    await _stabiliser(tester);
    expect(find.byType(SensorScreen), findsOneWidget);
    expect(find.text('Dernière valeur reçue'), findsOneWidget);

    await tester.tap(find.text('Voir l’historique'));
    await _stabiliser(tester);
    expect(find.byType(MeasurementScreen), findsOneWidget);
    expect(find.text('Historique — Température'), findsOneWidget);
  });

  testWidgets('creation d’une commande d’arrosage : statut pending',
      (WidgetTester tester) async {
    final _FakeApiClient api = _FakeApiClient();
    await _connecter(tester, api: api);

    await tester.tap(find.text('Serre A').first);
    await _stabiliser(tester);
    expect(find.byType(DeviceDetailsScreen), findsOneWidget);

    await tester.tap(find.text('Arroser maintenant'));
    await _stabiliser(tester);

    expect(api.commandesEnvoyees, contains('/api/devices/1/commands'));
    expect(find.text('En attente de l’ESP32…'), findsOneWidget);
    expect(find.text('Exécutée'), findsNothing);
  });

  testWidgets('deconnexion : retour a la connexion, pile videe',
      (WidgetTester tester) async {
    await _connecter(tester);

    await tester.tap(find.byTooltip('Réglages'));
    await _stabiliser(tester);
    expect(find.text('Réglages'), findsOneWidget);
    expect(find.text(_email), findsOneWidget);

    await tester.tap(find.text('Se déconnecter'));
    await _stabiliser(tester);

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
