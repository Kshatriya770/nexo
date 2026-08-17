import 'package:flutter/material.dart';

import '../theme/nexo_theme.dart';

/// A deterministic visual glyph derived from a device fingerprint.
///
/// Lineage: SSH randomart and Syncthing's device identicons. The purpose is not
/// decoration — a 52-character base32 string is genuinely hard for a person to
/// compare, and during pairing the user is asked to confirm that two devices
/// are talking to each other. A shape is compared at a glance; a string is not.
///
/// The glyph is a pure function of the fingerprint. Same device, same glyph,
/// on every screen and every platform. It carries no information the
/// fingerprint does not already carry, so it is safe to show anywhere the
/// fingerprint could be shown.
///
/// **Never treat a matching glyph as authentication.** It is a human aid with
/// far less entropy than the fingerprint; code compares full fingerprints.
class IdentityGlyph extends StatelessWidget {
  const IdentityGlyph({
    super.key,
    required this.fingerprint,
    this.size = 56,
    this.isLocal = false,
  });

  /// The device id (base32 fingerprint).
  final String fingerprint;

  final double size;

  /// Whether this is our own device. Drives which accent is used, matching the
  /// local/peer distinction the whole app uses.
  final bool isLocal;

  @override
  Widget build(BuildContext context) {
    final accent = isLocal ? NexoColors.local : NexoColors.peer;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _GlyphPainter(
          fingerprint: fingerprint,
          accent: accent,
          gridLine: Theme.of(context).colorScheme.outline,
        ),
        // The fingerprint is already rendered as text beside this glyph, so the
        // glyph itself is decorative to a screen reader.
        isComplex: false,
      ),
    );
  }
}

class _GlyphPainter extends CustomPainter {
  _GlyphPainter({
    required this.fingerprint,
    required this.accent,
    required this.gridLine,
  });

  final String fingerprint;
  final Color accent;
  final Color gridLine;

  /// Odd so the mirrored grid has a true centre column.
  static const _grid = 7;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / _grid;
    final bits = _bitsFrom(fingerprint);

    // Mirror about the vertical axis: symmetry is what makes a shape memorable
    // and comparable rather than reading as noise.
    const dataColumns = (_grid + 1) ~/ 2; // 4 of 7
    var bit = 0;

    for (var row = 0; row < _grid; row++) {
      for (var col = 0; col < dataColumns; col++) {
        final filled = bits[bit % bits.length];
        final heavy = bits[(bit + 17) % bits.length];
        bit++;

        if (!filled) continue;

        // Two weights give the glyph texture without a second colour.
        final inset = heavy ? cell * 0.12 : cell * 0.28;
        final paint = Paint()
          ..color = heavy ? accent : accent.withValues(alpha: 0.55)
          ..style = PaintingStyle.fill;

        for (final c in {col, _grid - 1 - col}) {
          final rect = Rect.fromLTWH(
            c * cell + inset,
            row * cell + inset,
            cell - inset * 2,
            cell - inset * 2,
          );
          canvas.drawRRect(
            RRect.fromRectAndRadius(rect, Radius.circular(cell * 0.18)),
            paint,
          );
        }
      }
    }
  }

  /// Expands the base32 fingerprint into a bit sequence.
  ///
  /// Each base32 character carries 5 bits, so a 52-character fingerprint gives
  /// 260 bits — far more than the 56 the grid consumes.
  static List<bool> _bitsFrom(String fingerprint) {
    const alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';
    final bits = <bool>[];
    for (final ch in fingerprint.toUpperCase().split('')) {
      final v = alphabet.indexOf(ch);
      if (v < 0) continue;
      for (var i = 4; i >= 0; i--) {
        bits.add((v >> i) & 1 == 1);
      }
    }
    // A malformed or empty fingerprint must still render something rather than
    // dividing by zero.
    return bits.isEmpty ? [false] : bits;
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.fingerprint != fingerprint || old.accent != accent;
}
