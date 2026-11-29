import 'package:material_ui/material_ui.dart';

/// Etat vide ou d'erreur reutilisable : icone, message et bouton
/// « Réessayer » (exercice 3, chapitre 16).
class EtatVide extends StatelessWidget {
  const EtatVide({
    super.key,
    required this.message,
    required this.onReessayer,
    this.icone = Icons.info_outline,
  });

  final String message;
  final VoidCallback onReessayer;
  final IconData icone;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icone, size: 48, color: Colors.grey),
          const SizedBox(height: 8),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: onReessayer,
            child: const Text('Réessayer'),
          ),
        ],
      ),
    );
  }
}
