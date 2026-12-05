import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../models/utilisateur.dart';
import '../services/api_client.dart';

/// Session de l'application : utilisateur connecte.
///
/// Connexion REELLE : `POST /api/login` renvoie un jeton JWT (RS256)
/// qui est stocke dans l'ApiClient. Ce dernier l'ajoute ensuite
/// automatiquement en header `Authorization: Bearer` sur chaque
/// requete suivante (les routes metier exigent ce jeton, sinon 401).
class AuthProvider extends ChangeNotifier {
  AuthProvider({ApiClient? api})
      : _api = api ?? ApiClient(),
        _proprietaire = api == null;

  final ApiClient _api;

  /// `true` si le client a ete cree ici (et doit donc etre libere).
  final bool _proprietaire;

  Utilisateur? _utilisateur;
  bool _enCours = false;
  String? _messageErreur;

  Utilisateur? get utilisateur => _utilisateur;
  bool get estConnecte => _utilisateur != null;
  bool get enCours => _enCours;
  String? get messageErreur => _messageErreur;

  Future<bool> connecter({
    required String email,
    required String motDePasse,
  }) async {
    _enCours = true;
    _messageErreur = null;
    notifyListeners();

    final ReponseApi reponse = await _api.post(
      '/api/login',
      <String, dynamic>{
        'email': email.trim(),
        'password': motDePasse,
      },
    );

    final dynamic jeton = reponse.corps?['token'];
    if (reponse.statusCode == 200 && jeton is String) {
      // Jeton conserve : l'ApiClient l'envoie desormais sur chaque requete.
      _api.token = jeton;
      final Map<String, dynamic> payload = _payloadDuJeton(jeton);
      final String username =
          (payload['username'] as String?) ?? email.trim();
      _utilisateur = Utilisateur(
        id: (payload['id'] is int) ? payload['id'] as int : 0,
        nom: _nomAffiche(username),
        email: username,
      );
      _messageErreur = null;
    } else {
      _api.token = null;
      _utilisateur = null;
      _messageErreur = switch (reponse.statusCode) {
        401 || 400 => 'Identifiants invalides',
        0 => 'API injoignable — vérifiez la connexion',
        _ => 'Erreur de connexion (${reponse.statusCode})',
      };
    }

    _enCours = false;
    notifyListeners();
    return _utilisateur != null;
  }

  /// Vide la session : utilise par l'ecran de reglages.
  void deconnecter() {
    _utilisateur = null;
    _api.token = null;
    _messageErreur = null;
    notifyListeners();
  }

  /// Decode le payload (2e segment) d'un JWT ; Map vide si illisible.
  static Map<String, dynamic> _payloadDuJeton(String jeton) {
    try {
      final List<String> parties = jeton.split('.');
      if (parties.length < 2) return <String, dynamic>{};
      final octets = base64Url.decode(base64Url.normalize(parties[1]));
      final dynamic decode = jsonDecode(utf8.decode(octets));
      return decode is Map<String, dynamic> ? decode : <String, dynamic>{};
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  /// `amel@example.com` -> `Amel` (affichage dans les reglages).
  static String _nomAffiche(String username) {
    final String base =
        username.contains('@') ? username.split('@').first : username;
    if (base.isEmpty) return username;
    return base[0].toUpperCase() + base.substring(1);
  }

  @override
  void dispose() {
    if (_proprietaire) _api.dispose();
    super.dispose();
  }
}
