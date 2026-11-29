import 'package:material_ui/material_ui.dart';

/// Etat de la connexion a l'API, tel que percus depuis le Dashboard.
enum ApiStatus { unknown, checking, online, offline }

/// Pastille d'etat de l'API, recuperee du squelette initial.
class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.status});

  final ApiStatus status;

  @override
  Widget build(BuildContext context) {
    final (label, color, icon) = switch (status) {
      ApiStatus.unknown => ('Non verifié', Colors.grey, Icons.help_outline),
      ApiStatus.checking => ('Connexion...', Colors.orange, Icons.hourglass_top),
      ApiStatus.online => ('API en ligne', Colors.green, Icons.check_circle),
      ApiStatus.offline => ('API hors ligne', Colors.red, Icons.error),
    };

    return Chip(
      avatar: Icon(icon, color: color, size: 18),
      label: Text(label, style: TextStyle(color: color)),
    );
  }
}
