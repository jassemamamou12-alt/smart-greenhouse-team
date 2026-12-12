import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Etat d'une mesure vis-a-vis des seuils de la serre.
enum EtatMesure { normale, tropBasse, tropHaute }

/// Bornes considerees normales pour un type de capteur.
class Seuil {
  const Seuil({
    required this.min,
    required this.max,
    required this.plage,
  });

  final double min;
  final double max;

  /// Plage affichee a l'ecran, exemple `15 à 20 °C`.
  final String plage;
}

/// Seuils centralises : une seule source de verite pour toute l'application.
const Map<String, Seuil> seuilsCapteurs = <String, Seuil>{
  'temperature': Seuil(min: 15, max: 20, plage: '15 à 20 °C'),
  'air_humidity': Seuil(min: 40, max: 80, plage: '40 à 80 %'),
  'light': Seuil(min: 20, max: 100, plage: '20 à 100 %'),
  'soil_moisture': Seuil(min: 30, max: 80, plage: '30 à 80 %'),
};

/// Icone unique par type de capteur.
IconData iconePourCapteur(String type) => switch (type) {
      'temperature' => Icons.thermostat_rounded,
      'air_humidity' => Icons.water_drop_rounded,
      'light' => Icons.wb_sunny_rounded,
      'soil_moisture' => Icons.grass_rounded,
      _ => Icons.sensors_rounded,
    };

/// Couleur d'identite visuelle par type de capteur (pour badges/graphiques).
Color couleurIdentiteCapteur(String type) => switch (type) {
      'temperature' => const Color(0xFFEA580C),
      'air_humidity' => Palette.ciel,
      'light' => Palette.ambre,
      'soil_moisture' => Palette.vert,
      _ => Palette.emeraude,
    };

/// Libelle francais par type de capteur (jamais le nom brut dans l'UI).
String libellePourCapteur(String type) => switch (type) {
      'temperature' => 'Température',
      'air_humidity' => "Humidité de l'air",
      'light' => 'Luminosité',
      'soil_moisture' => 'Humidité du sol',
      _ => type,
    };

/// Libelle compact pour les badges et grilles denses.
String libelleCourtCapteur(String type) => switch (type) {
      'temperature' => 'Temp.',
      'air_humidity' => 'Air',
      'light' => 'Lumière',
      'soil_moisture' => 'Sol',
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

/// Couleur partagee par etat.
Color couleurPourEtat(EtatMesure etat) => switch (etat) {
      EtatMesure.normale => Palette.vert,
      EtatMesure.tropBasse => Palette.corail,
      EtatMesure.tropHaute => Palette.corail,
    };

/// Icone associee a un etat de seuil.
IconData iconePourEtat(EtatMesure etat) => switch (etat) {
      EtatMesure.normale => Icons.check_circle_rounded,
      EtatMesure.tropBasse => Icons.south_rounded,
      EtatMesure.tropHaute => Icons.north_rounded,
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

/// Recommandation agronomique concise selon le capteur et son etat.
String conseilPourEtat(String type, EtatMesure etat) {
  if (etat == EtatMesure.normale) {
    return 'Conditions optimales pour la croissance sous serre.';
  }
  final bool bas = etat == EtatMesure.tropBasse;
  return switch (type) {
    'temperature' => bas
        ? 'Fermez les ouvrants et vérifiez l’isolation nocturne.'
        : 'Aérez le tunnel pour limiter le stress thermique.',
    'air_humidity' => bas
        ? 'Une brumisation légère améliorera la transpiration.'
        : 'Activez la ventilation pour éviter le mildiou.',
    'light' => bas
        ? 'Envisagez un éclairage d’appoint LED horticole.'
        : 'Déployez les toiles d’ombrage pour protéger le feuillage.',
    'soil_moisture' => bas
        ? 'Lancez un cycle d’arrosage depuis la fiche de la serre.'
        : 'Suspendez l’irrigation pour laisser le substrat respirer.',
    _ => 'Vérifiez le capteur et l’environnement de la serre.',
  };
}

/// Formate un horodatage en duree relative lisible en francais.
String formaterTempsRelatif(DateTime? date) {
  if (date == null) return 'Jamais vue';
  final Duration diff = DateTime.now().difference(date.toLocal());
  if (diff.inSeconds < 45) return 'En direct';
  if (diff.inMinutes < 60) return 'Il y a ${diff.inMinutes} min';
  if (diff.inHours < 24) return 'Il y a ${diff.inHours} h';
  return 'Il y a ${diff.inDays} j';
}
