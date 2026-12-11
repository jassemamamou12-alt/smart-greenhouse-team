import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Etat de la connexion a l'API, tel que percu depuis le Dashboard.
enum ApiStatus { unknown, checking, online, offline }

/// Pastille d'etat de l'API avec indicateur lumineux et contour doux.
///
/// Quand l'API est en ligne, la pastille verte <b>pulse</b> en boucle
/// (respiration ~1,4 s) pour signaler le temps reel.
class StatusBadge extends StatefulWidget {
  const StatusBadge({super.key, required this.status});

  final ApiStatus status;

  @override
  State<StatusBadge> createState() => _StatusBadgeState();
}

class _StatusBadgeState extends State<StatusBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _respiration = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void initState() {
    super.initState();
    if (widget.status == ApiStatus.online) {
      _respiration.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant StatusBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.status == ApiStatus.online) {
      if (!_respiration.isAnimating) {
        _respiration.repeat(reverse: true);
      }
    } else if (_respiration.isAnimating) {
      _respiration.stop();
      _respiration.value = 0;
    }
  }

  @override
  void dispose() {
    _respiration.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final (String label, Color color, IconData icon) = switch (widget.status) {
      ApiStatus.unknown => ('Non verifié', Palette.brume, Icons.help_outline),
      ApiStatus.checking => ('Connexion...', Palette.ambre, Icons.sync_rounded),
      ApiStatus.online => ('API en ligne', Palette.vert, Icons.cloud_done_rounded),
      ApiStatus.offline => ('API hors ligne', Palette.corail, Icons.cloud_off_rounded),
    };

    return AnimatedBuilder(
      animation: _respiration,
      builder: (BuildContext context, Widget? _) {
        // 0 -> 1 -> 0 : agrandit le point et fait varier le halo.
        final double pulse = Curves.easeInOut.transform(_respiration.value);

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
              Transform.scale(
                scale: 1 + 0.45 * pulse,
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    boxShadow: widget.status == ApiStatus.online
                        ? <BoxShadow>[
                            BoxShadow(
                              color: color.withAlpha((110 + 80 * pulse).round()),
                              blurRadius: 6 + 6 * pulse,
                              spreadRadius: 1 + 1.5 * pulse,
                            ),
                          ]
                        : null,
                  ),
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
      },
    );
  }
}
