import 'package:flutter/foundation.dart';

import '../models/utilisateur.dart';

/// Session de l'application : utilisateur connecte.
///
/// La connexion est simulee pour l'instant ; la version connectee
/// (chapitre 17) appellera `POST /api/login` puis stockera le JWT
/// dans `flutter_secure_storage`, sans changer les ecrans.
class AuthProvider extends ChangeNotifier {
  Utilisateur? _utilisateur;
  bool _enCours = false;
  String? _messageErreur;

  Utilisateur? get utilisateur => _utilisateur;
  bool get estConnecte => _utilisateur != null;
  bool get enCours => _enCours;
  String? get messageErreur => _messageErreur;

  /// Compte de demonstration : a remplacer par le vrai `POST /api/login`.
  static const String _emailDemo = 'amel@example.com';
  static const String _motDePasseDemo = 'serre2026';

  Future<bool> connecter({
    required String email,
    required String motDePasse,
  }) async {
    _enCours = true;
    _messageErreur = null;
    notifyListeners();

    await Future<void>.delayed(const Duration(milliseconds: 500));

    if (email.trim() == _emailDemo && motDePasse == _motDePasseDemo) {
      _utilisateur = const Utilisateur(
        id: 1,
        nom: 'Amel K.',
        email: _emailDemo,
      );
      _messageErreur = null;
    } else {
      _utilisateur = null;
      _messageErreur = 'Identifiants invalides';
    }

    _enCours = false;
    notifyListeners();
    return _utilisateur != null;
  }

  /// Vide la session : utilise par l'ecran de reglages.
  void deconnecter() {
    _utilisateur = null;
    _messageErreur = null;
    notifyListeners();
  }
}
