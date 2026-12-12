import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'providers/auth_provider.dart';
import 'providers/devices_provider.dart';
import 'screens/dashboard_screen.dart';
import 'screens/device_list_screen.dart';
import 'screens/intro_screen.dart';
import 'screens/login_screen.dart';
import 'screens/settings_screen.dart';
import 'services/api_client.dart';
import 'theme/app_theme.dart';
import 'widgets/effets.dart';

void main() {
  runApp(const SmartGreenhouseApp());
}

/// Point d'entree de l'application Smart Greenhouse.
///
/// L'ApiClient est cree UNE fois puis partage par l'AuthProvider,
/// le DevicesProvider et le badge d'etat : le jeton JWT pose au login
/// est donc disponible partout.
class SmartGreenhouseApp extends StatefulWidget {
  const SmartGreenhouseApp({
    super.key,
    this.apiClient,
    this.introActivee = true,
  });

  final ApiClient? apiClient;

  /// Affiche l'ecran d'entree (splash + presentation) au demarrage.
  /// Les tests le desactivent pour atteindre directement la connexion.
  final bool introActivee;

  @override
  State<SmartGreenhouseApp> createState() => _SmartGreenhouseAppState();
}

class _SmartGreenhouseAppState extends State<SmartGreenhouseApp> {
  late final ApiClient _client = widget.apiClient ?? ApiClient();

  @override
  void dispose() {
    if (widget.apiClient == null) {
      _client.dispose();
    }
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
        theme: AppTheme.claire(),
        initialRoute: widget.introActivee ? '/intro' : '/login',
        // Toutes les navigations passent par la transition maison
        // (fondu + glissement) definie dans `widgets/effets.dart`.
        onGenerateRoute: (RouteSettings settings) {
          final Widget? page = switch (settings.name) {
            '/intro' => const IntroScreen(),
            '/login' => const LoginScreen(),
            '/dashboard' => const DashboardScreen(),
            '/devices' => const DeviceListScreen(),
            '/settings' => const SettingsScreen(),
            _ => null,
          };
          if (page == null) return null;
          return RouteGlissement<dynamic>(page: page, settings: settings);
        },
      ),
    );
  }
}
