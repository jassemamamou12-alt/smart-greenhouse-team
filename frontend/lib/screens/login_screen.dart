import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../theme/app_theme.dart';

/// Ecran 1/7 — connexion a l'application.
///
/// Formulaire relie a l'AuthProvider : apres une connexion reussie,
/// il remplace l'ecran de connexion par le Dashboard (`pushReplacementNamed`).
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

  void _remplirDemo() {
    _emailControleur.text = 'amel@example.com';
    _motDePasseControleur.text = 'serre2026';
    setState(() => _erreur = null);
  }

  Widget _cercle(double taille, Color couleur) {
    return Container(
      width: taille,
      height: taille,
      decoration: BoxDecoration(shape: BoxShape.circle, color: couleur),
    );
  }

  Widget _pastille(IconData icone, String texte, Color couleur) {
    return Column(
      children: <Widget>[
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Palette.encre.withAlpha(10)),
            boxShadow: ombreDouce(alpha: 18, flou: 16, decalage: const Offset(0, 6)),
          ),
          child: Icon(icone, color: couleur, size: 22),
        ),
        const SizedBox(height: 6),
        Text(
          texte,
          style: const TextStyle(
            fontSize: 11.5,
            color: Palette.brume,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Palette.sable,
      body: Stack(
        children: <Widget>[
          // ----- En-tete botanique en vague -----
          ClipPath(
            clipper: _VagueClipper(),
            child: Container(
              height: 350,
              width: double.infinity,
              decoration: const BoxDecoration(gradient: Palette.hero),
              child: Stack(
                children: <Widget>[
                  Positioned(
                    top: -50,
                    right: -30,
                    child: _cercle(180, Colors.white.withAlpha(20)),
                  ),
                  Positioned(
                    top: 100,
                    left: -55,
                    child: _cercle(140, Palette.menthe.withAlpha(24)),
                  ),
                  Positioned(
                    top: 46,
                    right: 105,
                    child: _cercle(44, Colors.white.withAlpha(28)),
                  ),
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
                      // Badge logo + identite
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.white.withAlpha(32),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Palette.menthe.withAlpha(140),
                            width: 1.8,
                          ),
                          boxShadow: ombreGlow(Palette.menthe, alpha: 65, flou: 24),
                        ),
                        child: ClipOval(
                          child: Image.asset(
                            'assets/logo.png',
                            width: 72,
                            height: 72,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'Smart Greenhouse',
                        style: TextStyle(
                          fontSize: 29,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: -0.4,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withAlpha(24),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'Votre serre, connectée et sous contrôle',
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.white.withAlpha(230),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      const SizedBox(height: 26),

                      // Carte de connexion animee
                      TweenAnimationBuilder<double>(
                        tween: Tween<double>(begin: 0, end: 1),
                        duration: const Duration(milliseconds: 650),
                        curve: Curves.easeOutCubic,
                        builder:
                            (BuildContext context, double v, Widget? child) {
                          return Opacity(
                            opacity: v,
                            child: Transform.translate(
                              offset: Offset(0, 24 * (1 - v)),
                              child: child,
                            ),
                          );
                        },
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(28),
                            border: Border.all(
                              color: Palette.encre.withAlpha(10),
                            ),
                            boxShadow: ombreDouce(
                              alpha: 34,
                              flou: 36,
                              decalage: const Offset(0, 16),
                            ),
                          ),
                          child: Form(
                            key: _formKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                Row(
                                  children: <Widget>[
                                    const Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Text(
                                            'Bon retour',
                                            style: TextStyle(
                                              fontSize: 24,
                                              fontWeight: FontWeight.w800,
                                              color: Palette.encre,
                                              letterSpacing: -0.4,
                                            ),
                                          ),
                                          SizedBox(height: 3),
                                          Text(
                                            'Connectez-vous pour piloter vos serres',
                                            style: TextStyle(
                                              fontSize: 13.5,
                                              color: Palette.brume,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        gradient: Palette.doux,
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: const Icon(
                                        Icons.lock_open_rounded,
                                        color: Palette.vertProfond,
                                        size: 20,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 22),
                                TextFormField(
                                  controller: _emailControleur,
                                  textInputAction: TextInputAction.next,
                                  decoration: const InputDecoration(
                                    labelText: 'E-mail',
                                    prefixIcon: Icon(Icons.alternate_email_rounded),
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
                                  textInputAction: TextInputAction.done,
                                  onFieldSubmitted: (_) => _seConnecter(),
                                  decoration: InputDecoration(
                                    labelText: 'Mot de passe',
                                    prefixIcon: const Icon(Icons.lock_outline_rounded),
                                    suffixIcon: IconButton(
                                      icon: Icon(
                                        _masquerMotDePasse
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                      ),
                                      onPressed: () => setState(
                                        () => _masquerMotDePasse =
                                            !_masquerMotDePasse,
                                      ),
                                    ),
                                  ),
                                  obscureText: _masquerMotDePasse,
                                  validator: (String? v) =>
                                      (v == null || v.length < 8)
                                          ? 'Au moins 8 caractères'
                                          : null,
                                ),

                                if (_erreur != null) ...<Widget>[
                                  const SizedBox(height: 16),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 11,
                                    ),
                                    decoration: BoxDecoration(
                                      gradient: Palette.chaud,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: Palette.corail.withAlpha(80),
                                      ),
                                    ),
                                    child: Row(
                                      children: <Widget>[
                                        const Icon(
                                          Icons.error_outline_rounded,
                                          color: Palette.corail,
                                          size: 20,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            _erreur!,
                                            style: const TextStyle(
                                              color: Palette.corail,
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 22),

                                SizedBox(
                                  height: 54,
                                  child: _enCours
                                      ? const Center(
                                          child: CircularProgressIndicator(
                                            color: Palette.vert,
                                          ),
                                        )
                                      : DecoratedBox(
                                          decoration: BoxDecoration(
                                            gradient: Palette.action,
                                            borderRadius:
                                                BorderRadius.circular(18),
                                            boxShadow: ombreGlow(
                                              Palette.vert,
                                              alpha: 80,
                                              flou: 16,
                                            ),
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
                                                    BorderRadius.circular(18),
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
                                                    letterSpacing: 0.3,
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
                                const SizedBox(height: 18),

                                // Carte compte demo cliquable
                                InkWell(
                                  onTap: _remplirDemo,
                                  borderRadius: BorderRadius.circular(16),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 12,
                                    ),
                                    decoration: BoxDecoration(
                                      gradient: Palette.doux,
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: Palette.vert.withAlpha(45),
                                      ),
                                    ),
                                    child: Row(
                                      children: <Widget>[
                                        Container(
                                          padding: const EdgeInsets.all(8),
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            borderRadius:
                                                BorderRadius.circular(10),
                                          ),
                                          child: const Icon(
                                            Icons.key_rounded,
                                            color: Palette.vert,
                                            size: 18,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        const Expanded(
                                          child: Text(
                                            'Compte démo : amel@example.com\n'
                                            'Mot de passe : serre2026',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: Palette.vertProfond,
                                              fontWeight: FontWeight.w600,
                                              height: 1.4,
                                            ),
                                          ),
                                        ),
                                        const Icon(
                                          Icons.touch_app_rounded,
                                          size: 18,
                                          color: Palette.vert,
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
                      const SizedBox(height: 24),

                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: <Widget>[
                          _pastille(
                            Icons.thermostat_rounded,
                            'Climat',
                            const Color(0xFFEA580C),
                          ),
                          _pastille(
                            Icons.water_drop_rounded,
                            'Arrosage',
                            Palette.ciel,
                          ),
                          _pastille(
                            Icons.wb_sunny_rounded,
                            'Lumière',
                            Palette.ambre,
                          ),
                          _pastille(
                            Icons.grass_rounded,
                            'Substrat',
                            Palette.vert,
                          ),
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

/// Decoupe le bas de l'en-tete en forme de vague organique.
class _VagueClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final Path chemin = Path()
      ..lineTo(0, size.height - 52)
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
        size.height - 22,
      )
      ..lineTo(size.width, 0)
      ..close();
    return chemin;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}
