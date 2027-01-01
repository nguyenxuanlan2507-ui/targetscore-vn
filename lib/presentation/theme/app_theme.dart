import 'package:material_ui/material_ui.dart';

/// Bộ màu & giao diện chiến thuật hiện đại lấy cảm hứng từ huy hiệu
/// **Trung đoàn 3 — Đoàn Hoa Lư** (xanh quân phục ô-liu, vàng sao/lúa chín,
/// đỏ cờ Quyết Thắng trên nền tối độ tương phản cao, nhìn rõ cả ngoài nắng thao trường).
class AppTheme {
  const AppTheme._();

  static const String logoAssetPath = 'assets/images/logo_trung_doan_3.png';

  // Bảng màu chủ đạo Trung đoàn 3
  static const Color bgCanvas = Color(0xFF0C120E);
  static const Color surfaceDark = Color(0xFF141D17);
  static const Color surfaceCard = Color(0xFF1A261E);
  static const Color surfaceElevated = Color(0xFF223127);
  static const Color borderSubtle = Color(0xFF2E4234);

  static const Color olivePrimary = Color(0xFF5FA85A);
  static const Color oliveDeep = Color(0xFF264927);
  static const Color heritageGold = Color(0xFFE9BE4C);
  static const Color heritageGoldSoft = Color(0xFF3A3118);
  static const Color heritageCrimson = Color(0xFFD93B3B);
  static const Color heritageCrimsonSoft = Color(0xFF3B1A1A);
  static const Color skyAccent = Color(0xFF38A7E8);

  static const Color textPrimary = Color(0xFFF2F6F2);
  static const Color textMuted = Color(0xFFA2B5A7);

  static ThemeData darkTheme() {
    const cs = ColorScheme.dark(
      primary: olivePrimary,
      onPrimary: Color(0xFF071B09),
      primaryContainer: oliveDeep,
      onPrimaryContainer: Color(0xFFD7F5D4),
      secondary: heritageGold,
      onSecondary: Color(0xFF221A02),
      secondaryContainer: heritageGoldSoft,
      onSecondaryContainer: Color(0xFFFFE59B),
      tertiary: skyAccent,
      onTertiary: Color(0xFF041D2E),
      tertiaryContainer: Color(0xFF143145),
      onTertiaryContainer: Color(0xFFBEE7FF),
      error: Color(0xFFFF6B6B),
      onError: Color(0xFF2D0505),
      surface: bgCanvas,
      onSurface: textPrimary,
      surfaceContainerLowest: Color(0xFF090E0B),
      surfaceContainerLow: surfaceDark,
      surfaceContainer: surfaceCard,
      surfaceContainerHigh: surfaceElevated,
      surfaceContainerHighest: Color(0xFF2A3B30),
      onSurfaceVariant: textMuted,
      outline: Color(0xFF425A49),
      outlineVariant: borderSubtle,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: cs,
      scaffoldBackgroundColor: bgCanvas,
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF101913),
        foregroundColor: textPrimary,
        elevation: 0,
        scrolledUnderElevation: 2,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: textPrimary,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
        ),
      ),
      cardTheme: CardThemeData(
        color: surfaceCard,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: borderSubtle, width: 1),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: olivePrimary,
          foregroundColor: const Color(0xFF061608),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: textPrimary,
          side: const BorderSide(color: borderSubtle, width: 1.2),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: heritageGold,
        foregroundColor: const Color(0xFF1E1600),
        elevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        extendedTextStyle: const TextStyle(
          fontWeight: FontWeight.w800,
          fontSize: 14,
          letterSpacing: 0.2,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceDark,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: borderSubtle),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: borderSubtle),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: heritageGold, width: 1.6),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surfaceElevated,
        selectedColor: heritageGoldSoft,
        side: const BorderSide(color: borderSubtle),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        labelStyle: const TextStyle(fontSize: 12.5, color: textPrimary),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surfaceCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: borderSubtle),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: surfaceElevated,
        contentTextStyle: const TextStyle(color: textPrimary),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: borderSubtle),
        ),
      ),
    );
  }
}

/// Widget hiển thị huy hiệu Trung đoàn 3 có viền vàng tinh tế & fallback an toàn.
class TrungDoanLogo extends StatelessWidget {
  const TrungDoanLogo({
    super.key,
    this.size = 56,
    this.showGoldRing = true,
  });

  final double size;
  final bool showGoldRing;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(showGoldRing ? 2.5 : 0),
      decoration: showGoldRing
          ? BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  AppTheme.heritageGold,
                  Color(0xFFB3821E),
                  AppTheme.heritageCrimson,
                ],
              ),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.heritageGold.withValues(alpha: 0.25),
                  blurRadius: 12,
                  spreadRadius: 1,
                ),
              ],
            )
          : null,
      child: ClipOval(
        child: Image.asset(
          AppTheme.logoAssetPath,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => Container(
            color: AppTheme.heritageCrimson,
            alignment: Alignment.center,
            child: Icon(
              Icons.military_tech,
              color: AppTheme.heritageGold,
              size: size * 0.55,
            ),
          ),
        ),
      ),
    );
  }
}
