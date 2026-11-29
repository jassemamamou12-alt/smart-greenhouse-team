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

/// Client factice : evite tout appel reseau pendant les tests.
class _FakeApiClient implements ApiClient {
  @override
  Future<bool> checkHealth() async => true;

  @override
  Future<Map<String, dynamic>?> getJson(String path) async => null;

  @override
  void dispose() {}
}

const String _email = 'amel@example.com';
const String _motDePasse = 'serre2026';

Future<void> _pump(WidgetTester tester) async {
  // Ecran volontairement grand : le ListView du Dashboard construit
  // uniquement les items visibles, on veut tous les voir en test.
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(SmartGreenhouseApp(apiClient: _FakeApiClient()));
}

/// Connecte l'application jusqu'au Dashboard, donnees de demo chargees.
Future<void> _connecter(WidgetTester tester) async {
  await _pump(tester);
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

  testWidgets('creation d’une commande d’arrosage puis confirmation',
      (WidgetTester tester) async {
    await _connecter(tester);

    await tester.tap(find.text('Serre A').first);
    await tester.pumpAndSettle();
    expect(find.byType(DeviceDetailsScreen), findsOneWidget);

    await tester.tap(find.text('Arroser maintenant'));
    await tester.pump(const Duration(milliseconds: 400));

    // Etat transitoire : la commande est creee mais pas encore confirmee.
    expect(find.text('En attente de l’ESP32…'), findsOneWidget);

    // L'ESP32 (simule) confirme l'execution 4 s plus tard.
    await tester.pump(const Duration(seconds: 4));
    await tester.pump();
    expect(find.text('Exécutée'), findsOneWidget);
    expect(find.text('En attente de l’ESP32…'), findsNothing);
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

  // Tests sans widget : horloge reelle, les Future.delayed s'executent.
  test('DevicesProvider expose les compteurs du Dashboard', () async {
    final DevicesProvider provider = DevicesProvider();
    await provider.charger();

    expect(provider.etat, ChargementEtat.succes);
    expect(provider.devices, hasLength(3));
    expect(provider.nombreAppareilsActifs(), 2);
    expect(provider.deviceParId(1)?.name, 'Serre A');
    expect(provider.deviceParId(99), isNull);
    provider.dispose();
  });

  test('AuthProvider rejette un mauvais mot de passe', () async {
    final AuthProvider auth = AuthProvider();

    final bool ok = await auth.connecter(
      email: _email,
      motDePasse: 'faux',
    );

    expect(ok, isFalse);
    expect(auth.estConnecte, isFalse);
    expect(auth.messageErreur, 'Identifiants invalides');
    auth.dispose();
  });
}
