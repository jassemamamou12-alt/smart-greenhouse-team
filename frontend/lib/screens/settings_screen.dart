import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../providers/auth_provider.dart';

/// Ecran 7/7 — reglages : compte connecte, preferences, deconnexion.
///
/// La deconnexion vide toute la pile de navigation
/// (`pushNamedAndRemoveUntil`) : aucun retour arriere ne peut rouvrir
/// un ecran de l'application apres la deconnexion.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _notifications = true;

  void _seDeconnecter() {
    context.read<AuthProvider>().deconnecter();
    Navigator.of(context).pushNamedAndRemoveUntil(
      '/login',
      (Route<dynamic> route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final AuthProvider auth = context.watch<AuthProvider>();
    final String nom = auth.utilisateur?.nom ?? 'Utilisateur';
    final String email = auth.utilisateur?.email ?? '—';

    return Scaffold(
      appBar: AppBar(title: const Text('Réglages')),
      body: ListView(
        children: <Widget>[
          ListTile(
            leading: const CircleAvatar(
              backgroundColor: Colors.green,
              child: Icon(Icons.person, color: Colors.white),
            ),
            title: Text(nom),
            subtitle: Text(email),
          ),
          const Divider(),
          SwitchListTile(
            secondary: const Icon(Icons.notifications),
            title: const Text('Notifications d’alerte'),
            subtitle: const Text('Seuils de température et d’humidité'),
            value: _notifications,
            onChanged: (bool valeur) =>
                setState(() => _notifications = valeur),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.cloud_outlined),
            title: const Text('API'),
            subtitle: Text(AppConfig.apiBaseUrl),
          ),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: const Text('À propos'),
            subtitle: const Text('Smart Greenhouse — v1.0.0'),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.logout, color: Colors.red),
            title: const Text(
              'Se déconnecter',
              style: TextStyle(color: Colors.red),
            ),
            onTap: _seDeconnecter,
          ),
        ],
      ),
    );
  }
}
