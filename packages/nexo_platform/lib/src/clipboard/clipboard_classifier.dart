import 'dart:convert';

import 'package:nexo_domain/nexo_domain.dart';

/// Classifies clipboard text into one of the [TransferType] values PRD §28
/// asks for: text, URLs, code, and JSON.
///
/// Nothing here is security-critical. A misclassification costs a wrong icon in
/// history, never a leak — the sensitive-content decision is made separately by
/// `SensitiveContentDetector`, and deliberately so: mixing "what is this?" with
/// "is this a secret?" would let a classification tweak quietly change what
/// gets synced.
final class ClipboardClassifier {
  const ClipboardClassifier();

  /// URL schemes worth treating as a link rather than as text. Deliberately
  /// short: `Uri.tryParse` accepts almost anything with a colon in it, so
  /// `TODO: fix this` parses as a URI with scheme `todo`.
  static const Set<String> _linkSchemes = {
    'http',
    'https',
    'ftp',
    'ftps',
    'sftp',
    'ssh',
    'mailto',
    'file',
  };

  static final RegExp _codeToken = RegExp(
    r'(;\s*$)'
    r'|(\{\s*$)'
    r'|(^\s*\})'
    r'|(=>)'
    r'|(->)'
    r'|(^\s*(def|class|struct|enum|interface|fun|func|function|impl|module)\s)'
    r'|(^\s*(import|export|from|package|use|using|#include|require)\s)'
    r'|(^\s*(public|private|protected|static|final|const|let|var|val)\s)'
    r'|(^\s*(if|for|while|switch|match|return|throw|catch|else)\b)'
    r'|(^\s*(#!|//|/\*|\*|#\s|<!--|<\?php))'
    r'|(</[a-zA-Z])',
    multiLine: true,
  );

  TransferType classify(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return TransferType.text;

    if (_isJson(trimmed)) return TransferType.json;
    if (_isUrl(trimmed)) return TransferType.url;
    if (_isCode(trimmed)) return TransferType.code;
    return TransferType.text;
  }

  /// Only objects and arrays count. A bare `123` or `"hello"` is valid JSON by
  /// the spec and is obviously not what a user means by "I copied some JSON".
  bool _isJson(String trimmed) {
    final first = trimmed.codeUnitAt(0);
    const openBrace = 0x7B; // {
    const openBracket = 0x5B; // [
    if (first != openBrace && first != openBracket) return false;
    try {
      final decoded = jsonDecode(trimmed);
      return decoded is Map || decoded is List;
    } on FormatException {
      return false;
    }
  }

  bool _isUrl(String trimmed) {
    // A URL a user copied is one token. Anything with whitespace is prose that
    // happens to contain a link, and syncing it as a link would lose the rest.
    if (trimmed.contains(RegExp(r'\s'))) return false;

    final uri = Uri.tryParse(trimmed);
    if (uri == null) return false;
    if (!_linkSchemes.contains(uri.scheme.toLowerCase())) return false;

    // `mailto:` and `file:` have no authority; everything else needs a host, so
    // that `https:` alone is not treated as a link.
    if (uri.scheme == 'mailto') return uri.path.contains('@');
    if (uri.scheme == 'file') return uri.path.isNotEmpty;
    return uri.host.isNotEmpty;
  }

  /// Two independent signals, because either alone is wrong: a single
  /// `x = 1;` is code without indentation, and an indented poem is not code
  /// without a token.
  bool _isCode(String trimmed) {
    final lines = trimmed.split('\n');
    final hasToken = _codeToken.hasMatch(trimmed);
    if (!hasToken) return false;
    if (lines.length > 1) return true;

    // Single line: require something stronger than "contains a semicolon",
    // which any English sentence may.
    return RegExp(
      r'[;{}()\[\]=<>]',
    ).allMatches(trimmed).length >= 2;
  }
}
