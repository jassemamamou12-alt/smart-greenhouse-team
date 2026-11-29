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
/// L'ApiClient est fourni tel quel (il n'a pas d'etat a notifier) et
/// peut etre remplace par un client factice dans les tests.
class SmartGreenhouseApp extends StatelessWidget {
  const SmartGreenhouseApp({super.key, this.apiClient});

  final ApiClient? apiClient;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<ApiClient>.value(value: apiClient ?? ApiClient()),
        ChangeNotifierProvider<AuthProvider>(
          create: (_) => AuthProvider(),
        ),
        ChangeNotifierProvider<DevicesProvider>(
          create: (_) => DevicesProvider(),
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
