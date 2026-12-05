import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'providers/auth_provider.dart';
import 'providers/devices_provider.dart';
import 'screens/dashboard_screen.dart';
import 'screens/device_list_screen.dart';
import 'screens/login_screen.dart';
import 'screens/settings_screen.dart';
import 'services/api_client.dart';
import 'theme/app_theme.dart';

void main() {
  runApp(const SmartGreenhouseApp());
}

/// Point d'entree de l'application Smart Greenhouse.
///
/// L'ApiClient est cree UNE fois puis partage par l'AuthProvider,
/// le DevicesProvider et le badge d'etat : le jeton JWT pose au login
/// est donc disponible partout.
class SmartGreenhouseApp extends StatefulWidget {
  const SmartGreenhouseApp({super.key, this.apiClient});

  final ApiClient? apiClient;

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
