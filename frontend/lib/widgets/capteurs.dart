import 'package:material_ui/material_ui.dart';

/// Etat d'une mesure vis-a-vis des seuils de la serre.
enum EtatMesure { normale, tropBasse, tropHaute }

/// Bornes consideres normales pour un type de capteur.
class Seuil {
  const Seuil({
    required this.min,
    required this.max,
    required this.plage,
  });

  final double min;
  final double max;

  /// Plage affichee a l'ecran, exemple `18 à 30 °C`.
  final String plage;
}

/// Seuils centrales : une seule source de verite pour toute l'application
/// (chapitre 18, "seuils et couleurs centralises").
const Map<String, Seuil> seuilsCapteurs = <String, Seuil>{
  'temperature': Seuil(min: 18, max: 30, plage: '18 à 30 °C'),
  'air_humidity': Seuil(min: 40, max: 80, plage: '40 à 80 %'),
  'light': Seuil(min: 20, max: 100, plage: '20 à 100 %'),
  'soil_moisture': Seuil(min: 30, max: 80, plage: '30 à 80 %'),
};

/// Icone unique par type de capteur, appelee depuis le Dashboard,
/// la liste et le detail (pas trois copies du meme switch).
IconData iconePourCapteur(String type) => switch (type) {
      'temperature' => Icons.thermostat,
      'air_humidity' => Icons.water_drop,
      'light' => Icons.wb_sunny,
      'soil_moisture' => Icons.grass,
      _ => Icons.sensors,
    };

/// Libelle francais par type de capteur (jamais le nom brut dans l'UI).
String libellePourCapteur(String type) => switch (type) {
      'temperature' => 'Température',
      'air_humidity' => "Humidité de l'air",
      'light' => 'Luminosité',
      'soil_moisture' => 'Humidité du sol',
      _ => type,
    };

/// Compare une valeur a son seuil et renvoie l'etat correspondant.
EtatMesure evaluerMesure(String type, double valeur) {
  final Seuil? seuil = seuilsCapteurs[type];
  if (seuil == null) return EtatMesure.normale;
  if (valeur < seuil.min) return EtatMesure.tropBasse;
  if (valeur > seuil.max) return EtatMesure.tropHaute;
  return EtatMesure.normale;
}

/// Couleur partagee par etat : vert / rouge, definie une seule fois.
Color couleurPourEtat(EtatMesure etat) => switch (etat) {
      EtatMesure.normale => Colors.green,
      EtatMesure.tropBasse => Colors.red,
      EtatMesure.tropHaute => Colors.red,
    };

/// Message d'alerte adapte au type de capteur et a l'etat.
String messagePourEtat(String type, EtatMesure etat) {
  if (etat == EtatMesure.normale) return 'Valeur normale';
  final bool bas = etat == EtatMesure.tropBasse;
  return switch (type) {
    'temperature' => bas ? 'Trop froid' : 'Trop chaud',
    'air_humidity' => bas ? 'Air trop sec' : 'Air trop humide',
    'light' => bas ? 'Manque de lumière' : 'Lumière excessive',
    'soil_moisture' => bas ? 'Sol trop sec' : 'Sol trop humide',
    _ => bas ? 'Valeur trop basse' : 'Valeur trop haute',
  };
}
