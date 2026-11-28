import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';

/// Ecran 1/7 — connexion a l'application.
///
/// Formulaire (chapitre 15) relié a l'AuthProvider : apres une
/// connexion reussie, il remplace l'ecran de connexion par le
/// Dashboard (`pushReplacementNamed`) pour qu'un retour arriere
/// ne ramene jamais a l'ecran de connexion.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  // Palette de l'ecran
  static const Color _vertProfond = Color(0xFF0B3D2E);
  static const Color _vert = Color(0xFF1E8E5A);
  static const Color _menthe = Color(0xFF7BD389);
  static const Color _fond = Color(0xFFF2F7F3);
  static const Color _champ = Color(0xFFF1F6F2);
  static const Color _texte = Color(0xFF16261D);

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _emailControleur =
  TextEditingController(text: 'amel@example.com');
  final TextEditingController _motDePasseControleur = TextEditingController();
  bool _enCours = false;
  bool _masquerMotDePasse = true;
  String? _erreur;

  @override
  void dispose() {
    _emailControleur.dispose();
    _motDePasseControleur.dispose();
    super.dispose();
  }

  Future<void> _seConnecter() async {
    if (!_formKey.currentState!.validate()) return;

    // Provider lu avant le await : aucun contexte utilise apres une
    // attente asynchrone sans garde `mounted`.
    final AuthProvider auth = context.read<AuthProvider>();
    setState(() {
      _enCours = true;
      _erreur = null;
    });

    final bool ok = await auth.connecter(
      email: _emailControleur.text,
      motDePasse: _motDePasseControleur.text,
    );

    if (!mounted) return;
    setState(() => _enCours = false);

    if (ok) {
      Navigator.of(context).pushReplacementNamed('/dashboard');
    } else {
      setState(() => _erreur = auth.messageErreur);
    }
  }

  /// Style commun des champs de saisie.
  InputDecoration _decoration({
    required String label,
    required IconData icone,
    Widget? suffixe,
  }) {
    OutlineInputBorder bordure(Color couleur, [double largeur = 1.5]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: couleur, width: largeur),
        );

    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: Colors.black45),
      floatingLabelStyle: const TextStyle(
        color: _vert,
        fontWeight: FontWeight.w600,
      ),
      prefixIcon: Icon(icone, color: _vert),
      suffixIcon: suffixe,
      filled: true,
      fillColor: _champ,
      contentPadding:
      const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      enabledBorder: bordure(Colors.transparent),
      focusedBorder: bordure(_vert, 1.8),
      errorBorder: bordure(Colors.red.shade300),
      focusedErrorBorder: bordure(Colors.red.shade500, 1.8),
    );
  }

  /// Petit cercle decoratif de l'en-tete.
  Widget _cercle(double taille, int alpha) {
    return Container(
      width: taille,
      height: taille,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withAlpha(alpha),
      ),
    );
  }

  /// Pastille d'information sous la carte.
  Widget _pastille(IconData icone, String texte) {
    return Column(
      children: <Widget>[
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: _vert.withAlpha(30),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Icon(icone, color: _vert, size: 22),
        ),
        const SizedBox(height: 6),
        Text(
          texte,
          style: const TextStyle(
            fontSize: 12,
            color: Colors.black54,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _fond,
      body: Stack(
        children: <Widget>[
          // ----- En-tete en vague -----
          ClipPath(
            clipper: _VagueClipper(),
            child: Container(
              height: 330,
              width: double.infinity,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: <Color>[_vertProfond, _vert],
                ),
              ),
              child: Stack(
                children: <Widget>[
                  Positioned(top: -40, right: -30, child: _cercle(160, 25)),
                  Positioned(top: 90, left: -50, child: _cercle(130, 18)),
                  Positioned(top: 40, right: 90, child: _cercle(40, 30)),
                ],
              ),
            ),
          ),

          // ----- Contenu -----
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding:
                const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      // Logo + titre
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white.withAlpha(35),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white.withAlpha(90),
                            width: 1.5,
                          ),
                        ),
                        child: const Icon(
                          Icons.eco,
                          size: 44,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'Smart Greenhouse',
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: 0.4,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Votre serre, connectée et sous contrôle',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.white.withAlpha(220),
                        ),
                      ),
                      const SizedBox(height: 30),

                      // Carte animee (apparition en fondu + glissement)
                      TweenAnimationBuilder<double>(
                        tween: Tween<double>(begin: 0, end: 1),
                        duration: const Duration(milliseconds: 700),
                        curve: Curves.easeOutCubic,
                        builder:
                            (BuildContext context, double v, Widget? child) {
                          return Opacity(
                            opacity: v,
                            child: Transform.translate(
                              offset: Offset(0, 30 * (1 - v)),
                              child: child,
                            ),
                          );
                        },
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(28),
                            boxShadow: <BoxShadow>[
                              BoxShadow(
                                color: _vertProfond.withAlpha(40),
                                blurRadius: 36,
                                offset: const Offset(0, 16),
                              ),
                            ],
                          ),
                          child: Form(
                            key: _formKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                const Text(
                                  'Bon retour 👋',
                                  style: TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.w800,
                                    color: _texte,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                const Text(
                                  'Connectez-vous pour gérer votre serre',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    color: Colors.black54,
                                  ),
                                ),
                                const SizedBox(height: 24),
                                TextFormField(
                                  controller: _emailControleur,
                                  decoration: _decoration(
                                    label: 'E-mail',
                                    icone: Icons.alternate_email,
                                  ),
                                  keyboardType: TextInputType.emailAddress,
                                  validator: (String? v) =>
                                  (v == null || !v.contains('@'))
                                      ? 'E-mail invalide'
                                      : null,
                                ),
                                const SizedBox(height: 14),
                                TextFormField(
                                  controller: _motDePasseControleur,
                                  decoration: _decoration(
                                    label: 'Mot de passe',
                                    icone: Icons.lock_outline,
                                    suffixe: IconButton(
                                      icon: Icon(
                                        _masquerMotDePasse
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                        color: Colors.black38,
                                      ),
                                      onPressed: () => setState(() =>
                                      _masquerMotDePasse =
                                      !_masquerMotDePasse),
                                    ),
                                  ),
                                  obscureText: _masquerMotDePasse,
                                  validator: (String? v) =>
                                  (v == null || v.length < 8)
                                      ? 'Au moins 8 caractères'
                                      : null,
                                ),

                                // Message d'erreur
                                if (_erreur != null) ...<Widget>[
                                  const SizedBox(height: 16),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.red.shade50,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: Colors.red.shade100,
                                      ),
                                    ),
                                    child: Row(
                                      children: <Widget>[
                                        Icon(
                                          Icons.error_outline,
                                          color: Colors.red.shade600,
                                          size: 20,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            _erreur!,
                                            style: TextStyle(
                                              color: Colors.red.shade700,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 24),

                                // Bouton en degrade
                                SizedBox(
                                  height: 54,
                                  child: _enCours
                                      ? const Center(
                                    child: CircularProgressIndicator(
                                      color: _vert,
                                    ),
                                  )
                                      : DecoratedBox(
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(
                                        colors: <Color>[_vert, _menthe],
                                      ),
                                      borderRadius:
                                      BorderRadius.circular(16),
                                      boxShadow: <BoxShadow>[
                                        BoxShadow(
                                          color: _vert.withAlpha(90),
                                          blurRadius: 16,
                                          offset: const Offset(0, 8),
                                        ),
                                      ],
                                    ),
                                    child: ElevatedButton(
                                      onPressed: _seConnecter,
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor:
                                        Colors.transparent,
                                        shadowColor: Colors.transparent,
                                        foregroundColor: Colors.white,
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                          BorderRadius.circular(16),
                                        ),
                                      ),
                                      child: const Row(
                                        mainAxisAlignment:
                                        MainAxisAlignment.center,
                                        children: <Widget>[
                                          Text(
                                            'Se connecter',
                                            style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: 0.4,
                                            ),
                                          ),
                                          SizedBox(width: 8),
                                          Icon(
                                            Icons.arrow_forward_rounded,
                                            size: 20,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 20),

                                // Compte de demonstration
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 12,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _champ,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: const Row(
                                    children: <Widget>[
                                      Icon(
                                        Icons.key_rounded,
                                        color: _vert,
                                        size: 20,
                                      ),
                                      SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          'Compte de démonstration :\n'
                                              'amel@example.com / serre2026',
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            color: _vertProfond,
                                            height: 1.4,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 26),

                      // Pastilles decoratives
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: <Widget>[
                          _pastille(Icons.thermostat, 'Température'),
                          _pastille(Icons.water_drop_outlined, 'Humidité'),
                          _pastille(Icons.wb_sunny_outlined, 'Lumière'),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Decoupe le bas de l'en-tete en forme de vague.
class _VagueClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final Path chemin = Path()
      ..lineTo(0, size.height - 50)
      ..quadraticBezierTo(
        size.width * 0.25,
        size.height,
        size.width * 0.55,
        size.height - 30,
      )
      ..quadraticBezierTo(
        size.width * 0.85,
        size.height - 60,
        size.width,
        size.height - 20,
      )
      ..lineTo(size.width, 0)
      ..close();
    return chemin;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}