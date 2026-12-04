import 'package:material_ui/material_ui.dart';

/// Palette commune a toute l'application Smart Greenhouse.
///
/// Identite botanique haut de gamme : verts profonds, neutres chaleureux
/// et couleurs d'etat lisibles sur tous les ecrans.
abstract class Palette {
  // --- Verts (identite de la serre) ---
  static const Color foret = Color(0xFF042614);
  static const Color vertProfond = Color(0xFF0B3D2E);
  static const Color vert = Color(0xFF16A34A);
  static const Color emeraude = Color(0xFF10B981);
  static const Color menthe = Color(0xFF4ADE80);
  static const Color lime = Color(0xFFA3E635);

  // --- Neutres ---
  static const Color sable = Color(0xFFF3F7F2);
  static const Color brumeDouce = Color(0xFFEAF1EB);
  static const Color craie = Color(0xFFFFFFFF);
  static const Color encre = Color(0xFF0D1B14);
  static const Color brume = Color(0xFF5F7166);

  // --- Etats & capteurs ---
  static const Color ambre = Color(0xFFF59E0B);
  static const Color corail = Color(0xFFE11D48);
  static const Color ciel = Color(0xFF0284C7);
  static const Color violet = Color(0xFF7C3AED);

  /// Degrade principal : en-tetes, hero, boutons pleins.
  static const LinearGradient hero = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[foret, vertProfond, Color(0xFF157F4B)],
  );

  /// Degrade d'action : boutons d'arrosage et actions principales.
  static const LinearGradient action = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: <Color>[Color(0xFF15803D), Color(0xFF10B981)],
  );

  /// Degrade clair : cartes de mesure, pastilles.
  static const LinearGradient doux = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[Color(0xFFEDF9F0), Color(0xFFD9F3E1)],
  );

  /// Degrade chaud : alertes critiques.
  static const LinearGradient chaud = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[Color(0xFFFFE7EC), Color(0xFFFFD5DF)],
  );

  /// Degrade miel : avertissements / commandes en attente.
  static const LinearGradient miel = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[Color(0xFFFFF5DB), Color(0xFFFFE8B5)],
  );

  /// Degrade eau / irrigation.
  static const LinearGradient ocean = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[Color(0xFF0369A1), Color(0xFF0EA5E9)],
  );
}

/// Ombre douce et reutilisable (cartes posees sur le fond sable).
List<BoxShadow> ombreDouce({
  double alpha = 22,
  double flou = 24,
  Offset decalage = const Offset(0, 10),
}) =>
    <BoxShadow>[
      BoxShadow(
        color: Palette.vertProfond.withAlpha(alpha.round()),
        blurRadius: flou,
        offset: decalage,
      ),
    ];

/// Halo colore subtil autour d'un element actif ou d'un bouton.
List<BoxShadow> ombreGlow(Color couleur, {double alpha = 64, double flou = 18}) =>
    <BoxShadow>[
      BoxShadow(
        color: couleur.withAlpha(alpha.round()),
        blurRadius: flou,
        offset: const Offset(0, 8),
      ),
    ];

/// Theme Material 3 de l'application.
abstract class AppTheme {
  static ThemeData claire() {
    final ColorScheme scheme = ColorScheme.fromSeed(
      seedColor: Palette.vert,
      brightness: Brightness.light,
      primary: Palette.vert,
      secondary: Palette.emeraude,
      tertiary: Palette.lime,
      surface: Palette.craie,
      error: Palette.corail,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: Palette.sable,
      visualDensity: VisualDensity.adaptivePlatformDensity,

      appBarTheme: const AppBarTheme(
        backgroundColor: Palette.sable,
        foregroundColor: Palette.encre,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontSize: 21,
          fontWeight: FontWeight.w800,
          color: Palette.encre,
          letterSpacing: -0.4,
        ),
        iconTheme: IconThemeData(color: Palette.encre, size: 22),
      ),

      cardTheme: CardThemeData(
        color: Palette.craie,
        elevation: 0,
        shadowColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: Palette.encre.withAlpha(10)),
        ),
      ),

      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: Palette.vert,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
          textStyle: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.1,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: Palette.vertProfond,
          side: BorderSide(color: Palette.vert.withAlpha(75), width: 1.3),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
          textStyle: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
      ),

      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: Palette.vert,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Palette.sable,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
        hintStyle: const TextStyle(color: Palette.brume, fontSize: 14.5),
        labelStyle: const TextStyle(color: Palette.brume, fontSize: 14.5),
        floatingLabelStyle: const TextStyle(
          color: Palette.vert,
          fontWeight: FontWeight.w700,
        ),
        prefixIconColor: Palette.vert,
        suffixIconColor: Palette.brume,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: Palette.encre.withAlpha(14)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: Palette.vert, width: 1.8),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: Palette.corail),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: Palette.corail, width: 1.8),
        ),
      ),

      chipTheme: ChipThemeData(
        backgroundColor: Colors.white,
        side: BorderSide(color: Palette.encre.withAlpha(14)),
        labelStyle: const TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: Palette.encre,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
        ),
      ),

      dividerTheme: DividerThemeData(
        color: Palette.encre.withAlpha(12),
        thickness: 1,
        space: 1,
      ),

      listTileTheme: const ListTileThemeData(
        iconColor: Palette.brume,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(20)),
        ),
      ),

      snackBarTheme: SnackBarThemeData(
        backgroundColor: Palette.vertProfond,
        contentTextStyle: const TextStyle(
          color: Colors.white,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),

      splashFactory: InkRipple.splashFactory,
    );
  }
}
