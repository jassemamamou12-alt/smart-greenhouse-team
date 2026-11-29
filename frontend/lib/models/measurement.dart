/// Mesure ponctuelle envoyee par l'ESP32 et historisee par l'API.
class Measurement {
  const Measurement({
    required this.id,
    required this.deviceId,
    required this.sensor,
    required this.value,
    required this.unit,
    required this.measuredAt,
  });

  final int id;

  /// Identifiant de l'appareil proprietaire de la mesure.
  final int deviceId;

  /// Type du capteur : `temperature`, `air_humidity`, `light`, `soil_moisture`.
  final String sensor;

  /// Valeur numerique ; convertie en `double` meme si l'API renvoie un entier.
  final double value;

  final String unit;

  /// Instant de la mesure au format ISO 8601 (temps universel).
  final DateTime measuredAt;

  factory Measurement.fromJson(Map<String, dynamic> json) => Measurement(
        id: json['id'] as int,
        deviceId: json['deviceId'] as int,
        sensor: json['sensor'] as String,
        value: (json['value'] as num).toDouble(),
        unit: json['unit'] as String,
        measuredAt: DateTime.parse(json['measuredAt'] as String),
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'deviceId': deviceId,
        'sensor': sensor,
        'value': value,
        'unit': unit,
        'measuredAt': measuredAt.toIso8601String(),
      };
}
