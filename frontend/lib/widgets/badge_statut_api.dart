import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Etat de la connexion a l'API, tel que percu depuis le Dashboard.
enum ApiStatus { unknown, checking, online, offline }

/// Pastille d'etat de l'API avec indicateur lumineux et contour doux.
class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.status});

  final ApiStatus status;

  @override
  Widget build(BuildContext context) {
    final (String label, Color color, IconData icon) = switch (status) {
      ApiStatus.unknown => ('Non verifié', Palette.brume, Icons.help_outline),
      ApiStatus.checking => ('Connexion...', Palette.ambre, Icons.sync_rounded),
      ApiStatus.online => ('API en ligne', Palette.vert, Icons.cloud_done_rounded),
      ApiStatus.offline => ('API hors ligne', Palette.corail, Icons.cloud_off_rounded),
    };

    return AnimatedContainer(
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: color.withAlpha(22),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withAlpha(65)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              boxShadow: status == ApiStatus.online
                  ? <BoxShadow>[
                      BoxShadow(
                        color: color.withAlpha(110),
                        blurRadius: 6,
                        spreadRadius: 1,
                      ),
                    ]
                  : null,
            ),
          ),
          const SizedBox(width: 7),
          Icon(icon, color: color, size: 15),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.1,
            ),
          ),
        ],
      ),
    );
  }
}
