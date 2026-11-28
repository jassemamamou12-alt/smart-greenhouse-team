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
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _emailControleur =
      TextEditingController(text: 'amel@example.com');
  final TextEditingController _motDePasseControleur = TextEditingController();
  bool _enCours = false;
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                const Icon(Icons.eco, size: 64, color: Colors.green),
                const SizedBox(height: 8),
                Text(
                  'Smart Greenhouse',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 24),
                TextFormField(
                  controller: _emailControleur,
                  decoration: const InputDecoration(labelText: 'E-mail'),
                  keyboardType: TextInputType.emailAddress,
                  validator: (String? v) => (v == null || !v.contains('@'))
                      ? 'E-mail invalide'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _motDePasseControleur,
                  decoration:
                      const InputDecoration(labelText: 'Mot de passe'),
                  obscureText: true,
                  validator: (String? v) =>
                      (v == null || v.length < 8) ? 'Au moins 8 caractères' : null,
                ),
                if (_erreur != null) ...<Widget>[
                  const SizedBox(height: 12),
                  Text(
                    _erreur!,
                    style: const TextStyle(color: Colors.red),
                    textAlign: TextAlign.center,
                  ),
                ],
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: _enCours
                      ? const Center(child: CircularProgressIndicator())
                      : ElevatedButton(
                          onPressed: _seConnecter,
                          child: const Text('Se connecter'),
                        ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Compte de démonstration :\n'
                  'amel@example.com / serre2026',
                  style: Theme.of(context).textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
