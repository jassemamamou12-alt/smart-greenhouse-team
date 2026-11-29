/// Commande d'actionneur creee depuis l'application (exercice 1, chapitre 16).
///
/// Le cycle de vie est pilote par l'ESP32 : `pending` (createe par
/// l'application), puis `executed` ou `failed` (confirmation du firmware).
class Command {
  const Command({
    required this.id,
    required this.deviceId,
    required this.actuator,
    required this.action,
    this.durationSeconds,
    required this.status,
    required this.createdAt,
    this.executedAt,
  });

  final int id;
  final int deviceId;

  /// Actionneur cible : `pump` ou `led`.
  final String actuator;

  /// Action demandee : `on` ou `off`.
  final String action;

  /// Duree maximale en secondes avant arret automatique (ENF4).
  final int? durationSeconds;

  /// `pending`, `executed` ou `failed`.
  final String status;

  final DateTime createdAt;

  /// Instant de la confirmation par l'ESP32 ; `null` tant que `pending`.
  final DateTime? executedAt;

  bool get estEnAttente => status == 'pending';
  bool get estExecutee => status == 'executed';
  bool get estEchouee => status == 'failed';

  factory Command.fromJson(Map<String, dynamic> json) => Command(
        id: json['id'] as int,
        deviceId: json['deviceId'] as int,
        actuator: json['actuator'] as String,
        action: json['action'] as String,
        durationSeconds: json['durationSeconds'] as int?,
        status: json['status'] as String,
        createdAt: DateTime.parse(json['createdAt'] as String),
        executedAt: json['executedAt'] != null
            ? DateTime.parse(json['executedAt'] as String)
            : null,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'deviceId': deviceId,
        'actuator': actuator,
        'action': action,
        'durationSeconds': durationSeconds,
        'status': status,
        'createdAt': createdAt.toIso8601String(),
        'executedAt': executedAt?.toIso8601String(),
      };
}
