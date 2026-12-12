import 'sensor.dart';

/// Appareil (serre) connecte appartenant a l'utilisateur connecte.
///
/// Champs conformes au tableau 9.7 du contrat : `location` et
/// `lastSeenAt` sont nullables, `sensors` vaut toujours une liste.
class Device {
  const Device({
    required this.id,
    required this.name,
    this.location,
    required this.isActive,
    this.lastSeenAt,
    this.sensors = const <Sensor>[],
  });

  final int id;
  final String name;

  /// Emplacement physique, exemple `Tunnel 1`.
  final String? location;

  /// `false` = serre hors ligne ou jamais vue.
  final bool isActive;

  /// Derniere mesure recue par l'API ; `null` si l'appareil n'a jamais vu.
  final DateTime? lastSeenAt;

  final List<Sensor> sensors;

  /// Statut d'affichage « en ligne ».
  ///
  /// Le seed backend positionne `isActive` a `false` alors que l'ESP32
  /// publie en continu : on considere donc la serre en ligne si l'API le
  /// signale actif **ou** si une mesure a ete recue dans les 2 dernieres
  /// minutes (`lastSeenAt`).
  bool get enLigne {
    if (isActive) return true;
    final DateTime? vu = lastSeenAt;
    if (vu == null) return false;
    return DateTime.now().difference(vu.toLocal()).inSeconds < 120;
  }

  factory Device.fromJson(Map<String, dynamic> json) => Device(
        id: json['id'] as int,
        name: json['name'] as String,
        location: json['location'] as String?,
        isActive: json['isActive'] as bool,
        lastSeenAt: json['lastSeenAt'] != null
            ? DateTime.parse(json['lastSeenAt'] as String)
            : null,
        sensors: (json['sensors'] as List<dynamic>? ?? <dynamic>[])
            .map((dynamic s) => Sensor.fromJson(s as Map<String, dynamic>))
            .toList(),
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'location': location,
        'isActive': isActive,
        'lastSeenAt': lastSeenAt?.toIso8601String(),
        'sensors': sensors.map((Sensor s) => s.toJson()).toList(),
      };
}
