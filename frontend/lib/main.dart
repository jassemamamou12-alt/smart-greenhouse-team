import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'providers/auth_provider.dart';
import 'providers/devices_provider.dart';
import 'screens/dashboard_screen.dart';
import 'screens/device_list_screen.dart';
import 'screens/login_screen.dart';
import 'screens/settings_screen.dart';
import 'services/api_client.dart';

void main() {
  runApp(const SmartGreenhouseApp());
}

/// Point d'entree de l'application Smart Greenhouse.
///
/// Une seule instance de chaque provider est creee ici, en haut de
/// l'arbre : elle est partagee par tous les ecrans qui en ont besoin.
///
/// L'ApiClient est cree UNE fois (StatefulWidget) puis partage par
/// l'AuthProvider, le DevicesProvider et le Badge d'etat : le jeton
/// pose au login est donc visible de partout, et un seul `http.Client`
/// porte toutes les requetes. Un client factice peut etre injecte
/// dans les tests via [apiClient].
class SmartGreenhouseApp extends StatefulWidget {
  const SmartGreenhouseApp({super.key, this.apiClient});

  final ApiClient? apiClient;

  @override
  State<SmartGreenhouseApp> createState() => _SmartGreenhouseAppState();
}

class _SmartGreenhouseAppState extends State<SmartGreenhouseApp> {
  /// Instance unique : `late final` pour ne jamais en recréer.
  late final ApiClient _client = widget.apiClient ?? ApiClient();

  @override
  void dispose() {
    _client.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<ApiClient>.value(value: _client),
        ChangeNotifierProvider<AuthProvider>(
          create: (_) => AuthProvider(api: _client),
        ),
        ChangeNotifierProvider<DevicesProvider>(
          create: (_) => DevicesProvider(api: _client),
        ),
      ],
      child: MaterialApp(
        title: 'Smart Greenhouse',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorSchemeSeed: Colors.green,
          useMaterial3: true,
          cardTheme: const CardThemeData(
            margin: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          ),
        ),
        // Ecran affiche au demarrage : tant que personne n'est connecte,
        // on reste sur la connexion.
        initialRoute: '/login',
        routes: <String, WidgetBuilder>{
          '/login': (_) => const LoginScreen(),
          '/dashboard': (_) => const DashboardScreen(),
          '/devices': (_) => const DeviceListScreen(),
          '/settings': (_) => const SettingsScreen(),
        },
      ),
    );
  }
}
