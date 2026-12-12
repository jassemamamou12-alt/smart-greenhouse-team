import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../providers/auth_provider.dart';
import '../services/api_client.dart';
import '../theme/app_theme.dart';
import '../widgets/badge_statut_api.dart';
import '../widgets/effets.dart';
import '../widgets/section_titre.dart';

/// Ecran 7/7 — reglages : compte connecte, preferences, diagnostic API, deconnexion.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _notifications = true;
  bool _arrosageAuto = false;
  int _frequenceSecondes = 30;
  ApiStatus _statusApi = ApiStatus.unknown;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _testerApi();
    });
  }

  Future<void> _testerApi() async {
    setState(() => _statusApi = ApiStatus.checking);
    final bool ok = await context.read<ApiClient>().checkHealth();
    if (!mounted) return;
    setState(() => _statusApi = ok ? ApiStatus.online : ApiStatus.offline);
  }

  void _seDeconnecter() {
    context.read<AuthProvider>().deconnecter();
    Navigator.of(context).pushNamedAndRemoveUntil(
      '/login',
      (Route<dynamic> route) => false,
    );
  }

  String _initiales(String nom) {
    final List<String> parts =
        nom.trim().split(RegExp(r'\s+')).where((String p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'SG';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final AuthProvider auth = context.watch<AuthProvider>();
    final String nom = auth.utilisateur?.nom ?? 'Utilisateur';
    final String email = auth.utilisateur?.email ?? '—';

    return Scaffold(
      backgroundColor: Palette.sable,
      body: Column(
        children: <Widget>[
          const EnteteDegrade(
            titre: 'Réglages',
            sousTitre: 'Compte, alertes agronomiques et serveur connecté',
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
              children: <Widget>[
                // Carte profil utilisateur
                Apparition(
                  delai: 0,
                  child: Panneau(
                                    enfant: Row(
                                      children: <Widget>[
                                        Container(
                                          width: 58,
                                          height: 58,
                                          decoration: BoxDecoration(
                                            gradient: Palette.hero,
                                            borderRadius: BorderRadius.circular(20),
                                            boxShadow: ombreGlow(Palette.vert, alpha: 45, flou: 12),
                                          ),
                                          alignment: Alignment.center,
                                          child: Text(
                                            _initiales(nom),
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 20,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 14),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: <Widget>[
                                              Text(
                                                nom,
                                                style: const TextStyle(
                                                  fontSize: 17.5,
                                                  fontWeight: FontWeight.w800,
                                                  color: Palette.encre,
                                                ),
                                              ),
                                              const SizedBox(height: 3),
                                              Text(
                                                email,
                                                style: const TextStyle(
                                                  fontSize: 13.5,
                                                  color: Palette.brume,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const PastilleEtat(
                                          libelle: 'Connecté',
                                          couleur: Palette.vert,
                                          icone: Icons.verified_user_rounded,
                                        ),
                                      ],
                                    ),
                  ),
                ),

                Apparition(
                  delai: 70,
                  child: const SectionTitre(
                                    titre: 'Préférences de la serre',
                                    sousTitre: 'Alertes et cadence de rafraîchissement',
                  ),
                ),
                Apparition(
                  delai: 110,
                  child: Panneau(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 8,
                                    ),
                                    enfant: Column(
                                      children: <Widget>[
                                        SwitchListTile.adaptive(
                                          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                                          secondary: Container(
                                            padding: const EdgeInsets.all(9),
                                            decoration: BoxDecoration(
                                              color: Palette.vert.withAlpha(22),
                                              borderRadius: BorderRadius.circular(12),
                                            ),
                                            child: const Icon(
                                              Icons.notifications_active_rounded,
                                              color: Palette.vert,
                                              size: 20,
                                            ),
                                          ),
                                          title: const Text(
                                            'Notifications d’alerte',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                              color: Palette.encre,
                                            ),
                                          ),
                                          subtitle: const Text(
                                            'Seuils de température et d’humidité',
                                            style: TextStyle(fontSize: 12.5, color: Palette.brume),
                                          ),
                                          value: _notifications,
                                          activeTrackColor: Palette.vert,
                                          onChanged: (bool valeur) =>
                                              setState(() => _notifications = valeur),
                                        ),
                                        const Divider(),
                                        SwitchListTile.adaptive(
                                          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                                          secondary: Container(
                                            padding: const EdgeInsets.all(9),
                                            decoration: BoxDecoration(
                                              color: Palette.ciel.withAlpha(22),
                                              borderRadius: BorderRadius.circular(12),
                                            ),
                                            child: const Icon(
                                              Icons.water_drop_rounded,
                                              color: Palette.ciel,
                                              size: 20,
                                            ),
                                          ),
                                          title: const Text(
                                            'Suggestion d’arrosage intelligent',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                              color: Palette.encre,
                                            ),
                                          ),
                                          subtitle: const Text(
                                            'Rappel automatique si humidité du sol < 30 %',
                                            style: TextStyle(fontSize: 12.5, color: Palette.brume),
                                          ),
                                          value: _arrosageAuto,
                                          activeTrackColor: Palette.ciel,
                                          onChanged: (bool valeur) =>
                                              setState(() => _arrosageAuto = valeur),
                                        ),
                                        const Divider(),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 4,
                                            vertical: 12,
                                          ),
                                          child: Row(
                                            children: <Widget>[
                                              Container(
                                                padding: const EdgeInsets.all(9),
                                                decoration: BoxDecoration(
                                                  color: Palette.ambre.withAlpha(24),
                                                  borderRadius: BorderRadius.circular(12),
                                                ),
                                                child: const Icon(
                                                  Icons.timer_outlined,
                                                  color: Palette.ambre,
                                                  size: 20,
                                                ),
                                              ),
                                              const SizedBox(width: 14),
                                              const Expanded(
                                                child: Text(
                                                  'Fréquence ESP32',
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.w700,
                                                    color: Palette.encre,
                                                  ),
                                                ),
                                              ),
                                              for (final int sec in <int>[10, 30, 60]) ...<Widget>[
                                                Appui(
                                                  child: GestureDetector(
                                                    onTap: () =>
                                                        setState(() => _frequenceSecondes = sec),
                                                    child: AnimatedContainer(
                                                      duration: const Duration(milliseconds: 200),
                                                      margin: const EdgeInsets.only(left: 6),
                                                      padding: const EdgeInsets.symmetric(
                                                        horizontal: 10,
                                                        vertical: 5,
                                                      ),
                                                      decoration: BoxDecoration(
                                                        color: _frequenceSecondes == sec
                                                            ? Palette.vertProfond
                                                            : Palette.sable,
                                                        borderRadius: BorderRadius.circular(999),
                                                      ),
                                                      child: Text(
                                                        '${sec}s',
                                                        style: TextStyle(
                                                          fontSize: 12,
                                                          fontWeight: FontWeight.w700,
                                                          color: _frequenceSecondes == sec
                                                              ? Colors.white
                                                              : Palette.encre,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                  ),
                ),

                Apparition(
                  delai: 180,
                  child: const SectionTitre(
                                    titre: 'Serveur & application',
                                    sousTitre: 'Diagnostic API Symfony et version locale',
                  ),
                ),
                Apparition(
                  delai: 210,
                  child: Panneau(
                                    enfant: Column(
                                      children: <Widget>[
                                        Row(
                                          children: <Widget>[
                                            Container(
                                              padding: const EdgeInsets.all(9),
                                              decoration: BoxDecoration(
                                                color: Palette.sable,
                                                borderRadius: BorderRadius.circular(12),
                                              ),
                                              child: const Icon(
                                                Icons.cloud_outlined,
                                                color: Palette.vertProfond,
                                                size: 20,
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: <Widget>[
                                                  const Text(
                                                    'API',
                                                    style: TextStyle(
                                                      fontWeight: FontWeight.w800,
                                                      color: Palette.encre,
                                                    ),
                                                  ),
                                                  Text(
                                                    AppConfig.apiBaseUrl,
                                                    style: const TextStyle(
                                                      fontSize: 12.5,
                                                      color: Palette.brume,
                                                    ),
                                                    overflow: TextOverflow.ellipsis,
                                                  ),
                                                ],
                                              ),
                                            ),
                                            StatusBadge(status: _statusApi),
                                          ],
                                        ),
                                        const SizedBox(height: 12),
                                        Appui(
                                          child: SizedBox(
                                            width: double.infinity,
                                            child: OutlinedButton.icon(
                                              onPressed: _testerApi,
                                              icon: const Icon(Icons.network_check_rounded, size: 18),
                                              label: const Text('Tester la connexion API'),
                                            ),
                                          ),
                                        ),
                                        const Padding(
                                          padding: EdgeInsets.symmetric(vertical: 12),
                                          child: Divider(),
                                        ),
                                        Row(
                                          children: <Widget>[
                                            ClipRRect(
                                              borderRadius: BorderRadius.circular(10),
                                              child: Image.asset(
                                                'assets/logo.png',
                                                width: 32,
                                                height: 32,
                                                fit: BoxFit.cover,
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            const Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: <Widget>[
                                                  Text(
                                                    'À propos',
                                                    style: TextStyle(
                                                      fontWeight: FontWeight.w700,
                                                      color: Palette.encre,
                                                    ),
                                                  ),
                                                  Text(
                                                    'Smart Greenhouse — v1.0.0',
                                                    style: TextStyle(
                                                      fontSize: 12.5,
                                                      color: Palette.brume,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                  ),
                ),

                const SizedBox(height: 16),
                Apparition(
                  delai: 270,
                  child: Appui(
                    intensite: 0.97,
                    child: Container(
                                    decoration: BoxDecoration(
                                      gradient: Palette.chaud,
                                      borderRadius: BorderRadius.circular(22),
                                      border: Border.all(color: Palette.corail.withAlpha(75)),
                                    ),
                                    child: Material(
                                      type: MaterialType.transparency,
                                      borderRadius: BorderRadius.circular(22),
                                      clipBehavior: Clip.antiAlias,
                                      child: ListTile(
                                        contentPadding: const EdgeInsets.symmetric(
                                          horizontal: 18,
                                          vertical: 6,
                                        ),
                                        leading: Container(
                                          padding: const EdgeInsets.all(9),
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            borderRadius: BorderRadius.circular(12),
                                          ),
                                          child: const Icon(
                                            Icons.logout_rounded,
                                            color: Palette.corail,
                                            size: 20,
                                          ),
                                        ),
                                        title: const Text(
                                          'Se déconnecter',
                                          style: TextStyle(
                                            color: Palette.corail,
                                            fontWeight: FontWeight.w800,
                                            fontSize: 15.5,
                                          ),
                                        ),
                                        subtitle: const Text(
                                          'Fermer la session en cours sur cet appareil',
                                          style: TextStyle(fontSize: 12, color: Palette.brume),
                                        ),
                                        trailing: const Icon(
                                          Icons.arrow_forward_ios_rounded,
                                          size: 15,
                                          color: Palette.corail,
                                        ),
                                        onTap: _seDeconnecter,
                                      ),
                                    ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
