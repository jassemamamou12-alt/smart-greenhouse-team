/// Utilisateur connecte, tel que renvoye par `POST /api/login`.
class Utilisateur {
  const Utilisateur({
    required this.id,
    required this.nom,
    required this.email,
  });

  final int id;
  final String nom;
  final String email;

  factory Utilisateur.fromJson(Map<String, dynamic> json) => Utilisateur(
        id: json['id'] as int,
        nom: json['nom'] as String? ?? json['username'] as String? ?? '',
        email: json['email'] as String,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'nom': nom,
        'email': email,
      };
}
