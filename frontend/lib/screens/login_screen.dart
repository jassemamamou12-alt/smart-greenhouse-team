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
  static const Color _vertFonce = Color(0xFF1B5E20);
  static const Color _vertPrincipal = Color(0xFF2E7D32);
  static const Color _vertClair = Color(0xFF66BB6A);
  static const Color _vertPale = Color(0xFFE8F5E9);
  static const Color _texteSombre = Color(0xFF1F2D1F);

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
    OutlineInputBorder bordure(Color couleur, [double largeur = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: couleur, width: largeur),
        );

    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: Colors.black54),
      floatingLabelStyle: const TextStyle(
        color: _vertPrincipal,
        fontWeight: FontWeight.w600,
      ),
      prefixIcon: Icon(icone, color: _vertPrincipal),
      suffixIcon: suffixe,
      filled: true,
      fillColor: const Color(0xFFF6FAF6),
      contentPadding:
      const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      enabledBorder: bordure(const Color(0xFFD5E5D5)),
      focusedBorder: bordure(_vertPrincipal, 2),
      errorBorder: bordure(Colors.red.shade400),
      focusedErrorBorder: bordure(Colors.red.shade600, 2),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[_vertFonce, _vertPrincipal, _vertClair],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    // ----- Logo + titre -----
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: <BoxShadow>[
                          BoxShadow(
                            color: Colors.black.withAlpha(40),
                            blurRadius: 20,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.eco,
                        size: 52,
                        color: _vertPrincipal,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Smart Greenhouse',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Pilotez votre serre en toute simplicité',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.white.withAlpha(220),
                      ),
                    ),
                    const SizedBox(height: 28),

                    // ----- Carte du formulaire -----
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: <BoxShadow>[
                          BoxShadow(
                            color: Colors.black.withAlpha(45),
                            blurRadius: 30,
                            offset: const Offset(0, 12),
                          ),
                        ],
                      ),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            const Text(
                              'Connexion',
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                color: _texteSombre,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Entrez vos identifiants pour continuer',
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.black54,
                              ),
                            ),
                            const SizedBox(height: 24),
                            TextFormField(
                              controller: _emailControleur,
                              decoration: _decoration(
                                label: 'E-mail',
                                icone: Icons.email_outlined,
                              ),
                              keyboardType: TextInputType.emailAddress,
                              validator: (String? v) =>
                              (v == null || !v.contains('@'))
                                  ? 'E-mail invalide'
                                  : null,
                            ),
                            const SizedBox(height: 16),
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
                                    color: Colors.black45,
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

                            // ----- Message d'erreur -----
                            if (_erreur != null) ...<Widget>[
                              const SizedBox(height: 16),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.red.shade50,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: Colors.red.shade200,
                                  ),
                                ),
                                child: Row(
                                  children: <Widget>[
                                    Icon(
                                      Icons.error_outline,
                                      color: Colors.red.shade700,
                                      size: 20,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        _erreur!,
                                        style: TextStyle(
                                          color: Colors.red.shade800,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            const SizedBox(height: 24),

                            // ----- Bouton -----
                            SizedBox(
                              height: 52,
                              child: _enCours
                                  ? const Center(
                                child: CircularProgressIndicator(
                                  color: _vertPrincipal,
                                ),
                              )
                                  : ElevatedButton(
                                onPressed: _seConnecter,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: _vertPrincipal,
                                  foregroundColor: Colors.white,
                                  elevation: 3,
                                  shape: RoundedRectangleBorder(
                                    borderRadius:
                                    BorderRadius.circular(14),
                                  ),
                                ),
                                child: const Text(
                                  'Se connecter',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 20),

                            // ----- Compte de demonstration -----
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: _vertPale,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Row(
                                children: <Widget>[
                                  Icon(
                                    Icons.info_outline,
                                    color: _vertPrincipal,
                                    size: 20,
                                  ),
                                  SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'Compte de démonstration :\n'
                                          'amel@example.com / serre2026',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: _vertFonce,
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
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}