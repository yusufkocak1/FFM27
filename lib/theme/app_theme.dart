import 'package:material_ui/material_ui.dart';

abstract final class AppColors {
  static const forest = Color(0xFF0D3B26);
  static const green = Color(0xFF1EA453);
  static const greenSoft = Color(0xFF5BBF86);
  static const mint = Color(0xFFEAF6EE);
  static const mintDeep = Color(0xFFC9E9D4);
  static const cream = Color(0xFFF8F6F0);
  static const orange = Color(0xFFF2A35E);
  static const yellow = Color(0xFFFFD84D);
  static const win = Color(0xFF1EA453);
  static const loss = Color(0xFFE0574F);
  static const draw = Color(0xFF9AA39E);

  static const nightTop = Color(0xFF0F1F17);
  static const nightBottom = Color(0xFF0A2A1B);
  static const nightCard = Color(0xFF16291F);
}

abstract final class AppTheme {
  static ThemeData light() => _build(
    ColorScheme.fromSeed(
      seedColor: AppColors.green,
      primary: AppColors.green,
      onSurface: AppColors.forest,
      surface: Colors.white,
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: AppColors.cream,
      surfaceContainer: AppColors.cream,
      surfaceContainerHigh: AppColors.mint,
      primaryContainer: AppColors.mintDeep,
      onPrimaryContainer: AppColors.forest,
      secondaryContainer: AppColors.mintDeep,
      onSecondaryContainer: AppColors.forest,
      tertiary: AppColors.orange,
    ),
    card: Colors.white,
  );

  static ThemeData dark() => _build(
    ColorScheme.fromSeed(
      seedColor: AppColors.green,
      brightness: Brightness.dark,
      primary: AppColors.greenSoft,
      surface: AppColors.nightCard,
      tertiary: AppColors.orange,
    ),
    card: AppColors.nightCard,
  );

  static ThemeData _build(ColorScheme scheme, {required Color card}) {
    final base = ThemeData(colorScheme: scheme, useMaterial3: true);
    final text = base.textTheme;
    TextStyle? heavy(TextStyle? s, FontWeight w) => s?.copyWith(fontWeight: w, letterSpacing: -0.3);
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(22));
    return base.copyWith(
      scaffoldBackgroundColor: Colors.transparent,
      textTheme: text.copyWith(
        headlineLarge: heavy(text.headlineLarge, FontWeight.w900),
        headlineMedium: heavy(text.headlineMedium, FontWeight.w900),
        headlineSmall: heavy(text.headlineSmall, FontWeight.w800),
        titleLarge: heavy(text.titleLarge, FontWeight.w800),
        titleMedium: heavy(text.titleMedium, FontWeight.w700),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        foregroundColor: scheme.onSurface,
        titleTextStyle: heavy(text.titleLarge, FontWeight.w800)?.copyWith(color: scheme.onSurface),
      ),
      cardTheme: CardThemeData(
        color: card,
        elevation: 4,
        shadowColor: AppColors.forest.withValues(alpha: 0.12),
        surfaceTintColor: Colors.transparent,
        shape: shape,
        margin: EdgeInsets.zero,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          selectedBackgroundColor: scheme.primaryContainer,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        indicatorColor: scheme.primaryContainer,
        elevation: 8,
        shadowColor: AppColors.forest.withValues(alpha: 0.2),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      ),
      dialogTheme: DialogThemeData(backgroundColor: card, surfaceTintColor: Colors.transparent, shape: shape),
      listTileTheme: const ListTileThemeData(iconColor: AppColors.green),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant.withValues(alpha: 0.5)),
    );
  }
}

class AppBackground extends StatelessWidget {
  const AppBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: dark
              ? const [AppColors.nightTop, AppColors.nightBottom]
              : const [Color(0xFFF6FBF7), AppColors.mintDeep],
        ),
      ),
      child: child,
    );
  }
}

class Headline extends StatelessWidget {
  const Headline({super.key, required this.dark, required this.accent, this.size = 34, this.align = TextAlign.start});

  final String dark;
  final String accent;
  final double size;
  final TextAlign align;

  @override
  Widget build(BuildContext context) {
    final night = Theme.of(context).brightness == Brightness.dark;
    final style = TextStyle(fontSize: size, height: 1.05, fontWeight: FontWeight.w900, letterSpacing: -1);
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '$dark\n',
            style: style.copyWith(color: night ? Colors.white : AppColors.forest),
          ),
          TextSpan(
            text: accent,
            style: style.copyWith(color: night ? AppColors.greenSoft : AppColors.green),
          ),
        ],
      ),
      textAlign: align,
    );
  }
}

class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.icon, required this.label, required this.value, this.accent = false});

  final IconData icon;
  final String label;
  final String value;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = accent ? theme.colorScheme.primary : theme.colorScheme.onSurface;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        child: Column(
          children: [
            Icon(icon, size: 26, color: color),
            const SizedBox(height: 4),
            Text(label, style: theme.textTheme.bodyMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(value, style: theme.textTheme.titleLarge?.copyWith(color: color)),
          ],
        ),
      ),
    );
  }
}

class ProgressLine extends StatelessWidget {
  const ProgressLine({super.key, required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: LinearProgressIndicator(
        value: value.clamp(0.0, 1.0),
        minHeight: 8,
        color: AppColors.orange,
        backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
      ),
    );
  }
}

class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, this.icon});

  final String text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: AppColors.yellow, borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 14, color: AppColors.forest), const SizedBox(width: 4)],
          Text(
            text,
            style: const TextStyle(color: AppColors.forest, fontWeight: FontWeight.w800, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
