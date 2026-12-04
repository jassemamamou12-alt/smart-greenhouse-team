import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config.dart';

/// Reponse HTTP complete : code statut + corps JSON decode.
///
/// Le corps est conserve tel quel : [corps] expose un objet JSON,
/// [liste] un tableau JSON (les routes d'historique renvoient un
/// tableau nu). [statusCode] vaut `0` quand la requete n'a jamais pu
/// partir (hors ligne, timeout, CORS bloque).
class ReponseApi {
  const ReponseApi(this.statusCode, this._brut);

  final int statusCode;

  /// Corps decode : `Map` pour un objet, `List` pour un tableau,
  /// `null` si illisible ou absent.
  final Object? _brut;

  Map<String, dynamic>? get corps =>
      _brut is Map<String, dynamic> ? _brut : null;

  List<dynamic>? get liste => _brut is List<dynamic> ? _brut : null;

  /// Vrai si le serveur a repondu 2xx avec un corps exploitable.
  bool get ok =>
      statusCode >= 200 && statusCode < 300 && _brut != null;
}

/// Client HTTP pour parler a l'API Symfony.
///
/// Apporte :
///   - [token] : jeton JWT pose apres `POST /api/login`, automatiquement
///     ajoute en header `Authorization: Bearer` sur chaque requete
///     (les routes `/api/devices|sensors|measurements|commands` exigent
///     ce jeton, sinon 401) ;
///   - [get]/[post] : renvoient la reponse complete (statut + corps)
///     pour que l'appelant puisse distinguer un refus d'acces (401)
///     d'une coupure reseau (0) ;
///   - [getJson]/[checkHealth] : raccourcis historiques.
class ApiClient {
  ApiClient({http.Client? client, String? baseUrl})
      : _client = client ?? http.Client(),
        _baseUrl = baseUrl ?? AppConfig.apiBaseUrl;

  final http.Client _client;
  final String _baseUrl;

  /// Jeton JWT courant ; `null` tant que personne n'est connecte.
  /// Pose par l'AuthProvider apres `POST /api/login`, envoye en
  /// `Authorization: Bearer` sur chaque requete suivante.
  String? token;

  /// En-tetes communs : JSON attendu + jeton si on en a un.
  Map<String, String> get _enTetes => <String, String>{
        'Accept': 'application/ld+json, application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      };

  /// Appelle GET /api/health et renvoie `true` si l'API repond.
  Future<bool> checkHealth() async {
    try {
      final response = await _client
          .get(Uri.parse('$_baseUrl${AppConfig.healthEndpoint}'))
          .timeout(const Duration(seconds: 8));
      return response.statusCode == 200;
    } catch (_) {
      // API hors ligne, timeout, CORS... on considere que c'est KO.
      return false;
    }
  }

  /// GET generique renvoyant un Map, ou `null` en cas d'echec.
  Future<Map<String, dynamic>?> getJson(String path) async {
    final ReponseApi reponse = await get(path);
    return reponse.ok ? reponse.corps : null;
  }

  /// GET complet : renvoie le statut HTTP et le corps decode.
  Future<ReponseApi> get(String path) async {
    try {
      final response = await _client
          .get(Uri.parse('$_baseUrl$path'), headers: _enTetes)
          .timeout(const Duration(seconds: 8));
      return ReponseApi(response.statusCode, _decoder(response.body));
    } catch (_) {
      return const ReponseApi(0, null);
    }
  }

  /// POST JSON complet : renvoie le statut HTTP et le corps decode.
  Future<ReponseApi> post(String path, Map<String, dynamic> corps) async {
    try {
      final response = await _client
          .post(
            Uri.parse('$_baseUrl$path'),
            headers: <String, String>{
              ..._enTetes,
              'Content-Type': 'application/json',
            },
            body: jsonEncode(corps),
          )
          .timeout(const Duration(seconds: 8));
      return ReponseApi(response.statusCode, _decoder(response.body));
    } catch (_) {
      return const ReponseApi(0, null);
    }
  }

  /// Decode le corps en objet ou tableau JSON ; `null` si illisible.
  Object? _decoder(String body) {
    try {
      return jsonDecode(body);
    } catch (_) {
      return null;
    }
  }

  void dispose() => _client.close();
}
