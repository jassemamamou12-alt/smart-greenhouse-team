import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Etat vide ou d'erreur reutilisable avec illustration botanique.
class EtatVide extends StatelessWidget {
  const EtatVide({
    super.key,
    required this.message,
    required this.onReessayer,
    this.sousTitre,
    this.icone = Icons.eco_outlined,
  });

  final String message;
  final String? sousTitre;
  final VoidCallback onReessayer;
  final IconData icone;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 360),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 30),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: Palette.encre.withAlpha(12)),
            boxShadow: ombreDouce(alpha: 18, flou: 26),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 74,
                height: 74,
                decoration: BoxDecoration(
                  gradient: Palette.doux,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Palette.vert.withAlpha(45),
                    width: 1.5,
                  ),
                ),
                child: Icon(icone, size: 34, color: Palette.vertProfond),
              ),
              const SizedBox(height: 18),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: Palette.encre,
                  letterSpacing: -0.2,
                ),
              ),
              if (sousTitre != null) ...<Widget>[
                const SizedBox(height: 6),
                Text(
                  sousTitre!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: Palette.brume,
                    height: 1.4,
                  ),
                ),
              ],
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: onReessayer,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Réessayer'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
