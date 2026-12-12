import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/device.dart';
import '../models/measurement.dart';
import '../providers/devices_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/capteurs.dart';
import '../widgets/carte_appareil.dart';
import '../widgets/effets.dart';
import '../widgets/etat_vide.dart';
import '../widgets/section_titre.dart';
import '../widgets/squelette.dart';
import 'device_details_screen.dart';

enum _FiltreSerre { toutes, actives, horsLigne, alertes }

/// Ecran 3/7 — liste des serres de l'utilisateur avec recherche et filtres.
class DeviceListScreen extends StatefulWidget {
  const DeviceListScreen({super.key});

  @override
  State<DeviceListScreen> createState() => _DeviceListScreenState();
}

class _DeviceListScreenState extends State<DeviceListScreen> {
  final TextEditingController _recherche = TextEditingController();
  _FiltreSerre _filtre = _FiltreSerre.toutes;

  @override
  void dispose() {
    _recherche.dispose();
    super.dispose();
  }

  bool _aAlerte(DevicesProvider provider, Device device) {
    if (!device.enLigne) return false;
    return provider.dernieresValeurs(device.id).any(
          (Measurement m) =>
              evaluerMesure(m.sensor, m.value) != EtatMesure.normale,
        );
  }

  List<Device> _filtrer(DevicesProvider provider, List<Device> devices) {
    final String q = _recherche.text.trim().toLowerCase();
    return devices.where((Device d) {
      final bool matchFiltre = switch (_filtre) {
        _FiltreSerre.toutes => true,
        _FiltreSerre.actives => d.enLigne,
        _FiltreSerre.horsLigne => !d.enLigne,
        _FiltreSerre.alertes => _aAlerte(provider, d),
      };
      if (!matchFiltre) return false;
      if (q.isEmpty) return true;
      return d.name.toLowerCase().contains(q) ||
          (d.location?.toLowerCase().contains(q) ?? false);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Palette.sable,
      body: Consumer<DevicesProvider>(
        builder: (BuildContext context, DevicesProvider provider, _) {
          final List<Device> devices = provider.devices;
          final int actifs = devices.where((Device d) => d.enLigne).length;
          final int alertes =
              devices.where((Device d) => _aAlerte(provider, d)).length;
          final int totalCapteurs = devices.fold<int>(
            0,
            (int sum, Device d) => sum + d.sensors.length,
          );
          final List<Device> filtres = _filtrer(provider, devices);

          return Column(
            children: <Widget>[
              EnteteDegrade(
                titre: 'Mes appareils',
                sousTitre:
                    '${devices.length} serre(s) · $actifs active(s) · $totalCapteurs capteur(s)',
                bas: TextField(
                  controller: _recherche,
                  onChanged: (_) => setState(() {}),
                  style: const TextStyle(color: Palette.encre, fontSize: 14.5),
                  decoration: InputDecoration(
                    hintText: 'Rechercher une serre ou un tunnel…',
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 13,
                    ),
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      color: Palette.vert,
                    ),
                    suffixIcon: _recherche.text.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: () {
                              _recherche.clear();
                              setState(() {});
                            },
                          ),
                  ),
                ),
              ),
              Expanded(
                child: switch (provider.etat) {
                  ChargementEtat.initial ||
                  ChargementEtat.enCours =>
                    const Center(child: SqueletteCartes()),
                  ChargementEtat.erreur => EtatVide(
                      icone: Icons.cloud_off_rounded,
                      message: provider.messageErreur ?? 'Erreur de chargement',
                      onReessayer: provider.charger,
                    ),
                  ChargementEtat.succes when devices.isEmpty => EtatVide(
                      message: 'Aucun appareil pour le moment',
                      sousTitre:
                          'Ajoutez votre première serre ESP32 pour démarrer.',
                      onReessayer: provider.charger,
                    ),
                  ChargementEtat.succes => RefreshIndicator(
                      color: Palette.vert,
                      onRefresh: provider.rafraichirSilencieusement,
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                        children: <Widget>[
                          // Barre de filtres
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: <Widget>[
                                _ChipFiltre(
                                  libelle: 'Toutes (${devices.length})',
                                  selectionne: _filtre == _FiltreSerre.toutes,
                                  onTap: () => setState(
                                    () => _filtre = _FiltreSerre.toutes,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                _ChipFiltre(
                                  libelle: 'Actives ($actifs)',
                                  selectionne: _filtre == _FiltreSerre.actives,
                                  onTap: () => setState(
                                    () => _filtre = _FiltreSerre.actives,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                _ChipFiltre(
                                  libelle:
                                      'Hors ligne (${devices.length - actifs})',
                                  selectionne:
                                      _filtre == _FiltreSerre.horsLigne,
                                  onTap: () => setState(
                                    () => _filtre = _FiltreSerre.horsLigne,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                _ChipFiltre(
                                  libelle: 'Alertes ($alertes)',
                                  couleurAccent: Palette.corail,
                                  selectionne: _filtre == _FiltreSerre.alertes,
                                  onTap: () => setState(
                                    () => _filtre = _FiltreSerre.alertes,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),

                          if (filtres.isEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 24),
                              child: EtatVide(
                                icone: Icons.filter_alt_off_rounded,
                                message: 'Aucune serre ne correspond au filtre',
                                sousTitre:
                                    'Essayez un autre mot-clé ou affichez toutes les serres.',
                                onReessayer: () {
                                  _recherche.clear();
                                  setState(
                                    () => _filtre = _FiltreSerre.toutes,
                                  );
                                },
                              ),
                            )
                          else
                            for (final MapEntry<int, Device> entree
                                in filtres.asMap().entries)
                              Apparition(
                                delai: 100 +
                                    (entree.key > 4 ? 4 : entree.key) * 60,
                                child: CarteAppareil(
                                  device: entree.value,
                                  commandeEnAttente:
                                      provider.aCommandeEnAttente(
                                          entree.value.id),
                                  dernieresMesures: entree.value.enLigne
                                      ? provider.dernieresValeurs(
                                          entree.value.id)
                                      : const <Measurement>[],
                                  onTap: () => Navigator.push(
                                    context,
                                    RouteGlissement<void>(
                                      page: DeviceDetailsScreen(
                                          deviceId: entree.value.id),
                                    ),
                                  ),
                                ),
                              ),
                        ],
                      ),
                    ),
                },
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ChipFiltre extends StatelessWidget {
  const _ChipFiltre({
    required this.libelle,
    required this.selectionne,
    required this.onTap,
    this.couleurAccent = Palette.vert,
  });

  final String libelle;
  final bool selectionne;
  final VoidCallback onTap;
  final Color couleurAccent;

  @override
  Widget build(BuildContext context) {
    return Appui(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: selectionne ? couleurAccent : Colors.white,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selectionne ? couleurAccent : Palette.encre.withAlpha(16),
            ),
            boxShadow: selectionne
                ? ombreGlow(couleurAccent, alpha: 45, flou: 10)
                : null,
          ),
          child: Text(
            libelle,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: selectionne ? Colors.white : Palette.encre,
            ),
          ),
        ),
      ),
    );
  }
}
