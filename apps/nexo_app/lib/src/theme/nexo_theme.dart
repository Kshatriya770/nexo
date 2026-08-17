import 'package:flutter/material.dart';

/// Nexo's visual language.
///
/// The product is about the link between two machines you own, so the palette
/// carries that structurally: [local] marks this device, [peer] marks the other
/// one. Those two colours mean something and are used for nothing else.
///
/// Everything else is deliberately quiet. Per PRD §41 the sophistication should
/// come from the engineering, not from decoration.
abstract final class NexoColors {
  // Ground and structure — cool neutrals, so the two accents stay legible.
  static const ink = Color(0xFF101418);
  static const inkRaised = Color(0xFF171C22);
  static const inkLine = Color(0xFF232A32);

  static const paper = Color(0xFFF7F8FA);
  static const paperRaised = Color(0xFFFFFFFF);
  static const paperLine = Color(0xFFE3E7EC);

  static const textDark = Color(0xFFE6EAEE);
  static const textLight = Color(0xFF101418);
  static const mutedDark = Color(0xFF8A94A0);
  static const mutedLight = Color(0xFF697585);

  /// This device. Never used for anything else.
  static const local = Color(0xFF6E7BFF);

  /// A paired device. Never used for anything else.
  static const peer = Color(0xFFE8A33D);

  static const fail = Color(0xFFE5484D);
  static const ok = Color(0xFF43C08A);
}

/// Type treatment is where the personality lives, not the font files.
///
/// System faces are used on purpose: Nexo is local-first, and `google_fonts`
/// fetches over the network at runtime, which would fail offline — exactly the
/// condition the product promises to work in.
abstract final class NexoType {
  /// Monospace is the data voice: fingerprints, addresses, byte counts.
  /// Anything a machine produced is set in it.
  static const monoFamily = 'Menlo';
  static const monoFallback = <String>['SF Mono', 'Roboto Mono', 'monospace'];

  /// Instrument labels. Small, wide-tracked, uppercase — they name a reading
  /// rather than speak in sentences.
  static const label = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w600,
    letterSpacing: 1.2,
    height: 1.2,
  );

  static const display = TextStyle(
    fontSize: 26,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.5,
    height: 1.15,
  );

  static const title = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.2,
  );

  static const body = TextStyle(fontSize: 14, height: 1.45);

  static const mono = TextStyle(
    fontFamily: monoFamily,
    fontFamilyFallback: monoFallback,
    fontSize: 13,
    height: 1.5,
    // Tabular figures keep byte counts from jittering as they climb.
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static const monoSmall = TextStyle(
    fontFamily: monoFamily,
    fontFamilyFallback: monoFallback,
    fontSize: 11.5,
    height: 1.5,
    fontFeatures: [FontFeature.tabularFigures()],
  );
}

abstract final class NexoSpace {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 16.0;
  static const lg = 24.0;
  static const xl = 40.0;
}

abstract final class NexoTheme {
  static ThemeData dark() => _build(
    brightness: Brightness.dark,
    ground: NexoColors.ink,
    raised: NexoColors.inkRaised,
    line: NexoColors.inkLine,
    text: NexoColors.textDark,
    muted: NexoColors.mutedDark,
  );

  static ThemeData light() => _build(
    brightness: Brightness.light,
    ground: NexoColors.paper,
    raised: NexoColors.paperRaised,
    line: NexoColors.paperLine,
    text: NexoColors.textLight,
    muted: NexoColors.mutedLight,
  );

  static ThemeData _build({
    required Brightness brightness,
    required Color ground,
    required Color raised,
    required Color line,
    required Color text,
    required Color muted,
  }) {
    final scheme = ColorScheme(
      brightness: brightness,
      primary: NexoColors.local,
      onPrimary: Colors.white,
      secondary: NexoColors.peer,
      onSecondary: NexoColors.ink,
      error: NexoColors.fail,
      onError: Colors.white,
      surface: ground,
      onSurface: text,
      surfaceContainerHighest: raised,
      outline: line,
      outlineVariant: line,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: ground,
      // Hairlines, not shadows. Elevation reads as decoration at this density.
      dividerTheme: DividerThemeData(color: line, thickness: 1, space: 1),
      cardTheme: CardThemeData(
        color: raised,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: line),
        ),
        margin: EdgeInsets.zero,
      ),
      textTheme: TextTheme(
        displaySmall: NexoType.display.copyWith(color: text),
        titleMedium: NexoType.title.copyWith(color: text),
        bodyMedium: NexoType.body.copyWith(color: text),
        labelSmall: NexoType.label.copyWith(color: muted),
        bodySmall: NexoType.monoSmall.copyWith(color: muted),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          textStyle: NexoType.title.copyWith(fontSize: 14),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: NexoColors.local),
      ),
    );
  }
}

/// A small uppercase instrument label.
class NexoLabel extends StatelessWidget {
  const NexoLabel(this.text, {super.key, this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: NexoType.label.copyWith(
        color: color ?? Theme.of(context).textTheme.labelSmall?.color,
      ),
    );
  }
}
