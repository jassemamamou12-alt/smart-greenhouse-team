/// Capteur d'une serre connectee.
///
/// Reflete exactement le contrat JSON de l'API (chapitre 9 du cours) :
/// les trois champs du tableau 9.6.
class Sensor {
  const Sensor({
    required this.id,
    required this.type,
    required this.unit,
  });

  final int id;

  /// Type du capteur, tel que renvoye par l'API :
  /// `temperature`, `air_humidity`, `light` ou `soil_moisture`.
  final String type;

  /// Unite affichee a l'ecran : `°C` ou `%`.
  final String unit;

  factory Sensor.fromJson(Map<String, dynamic> json) => Sensor(
        id: json['id'] as int,
        type: json['type'] as String,
        unit: json['unit'] as String,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'type': type,
        'unit': unit,
      };
}
