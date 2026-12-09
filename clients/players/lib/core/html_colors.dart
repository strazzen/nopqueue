import 'dart:math' as math;

import 'package:flutter/painting.dart';

/// Makes the colours written in an announcement's HTML readable on the current background.
///
/// The text often comes pasted from Facebook, Instagram or Word with its own colour (almost black):
/// in dark mode it would be black on black. Inline styles win over the theme in the HTML widget, so the
/// colours are fixed in the HTML itself:
/// - a text `color` with too little contrast on [background] is removed (the theme's colour is used);
/// - text on a light `background-color` (highlighter) without its own colour gets a dark one, otherwise
///   in dark mode it would be light text on a light highlight.
String adaptHtmlColors(String html, Color background) {
  return html.replaceAllMapped(_styleAttribute, (m) {
    final quote = m.group(1)!;
    final adapted = _adaptStyle(m.group(2)!, background);
    return adapted.isEmpty ? '' : ' style=$quote$adapted$quote';
  });
}

const _minContrast = 2.5;
const _darkText = '#111827';

final _styleAttribute = RegExp(r'''\s+style\s*=\s*(["'])(.*?)\1''', caseSensitive: false, dotAll: true);

String _adaptStyle(String style, Color background) {
  final declarations = <MapEntry<String, String>>[];
  for (final part in style.split(';')) {
    final i = part.indexOf(':');
    if (i <= 0) continue;
    declarations.add(MapEntry(part.substring(0, i).trim().toLowerCase(), part.substring(i + 1).trim()));
  }

  final highlight = declarations.where((d) => d.key == 'background-color' || d.key == 'background').map((d) => parseCssColor(d.value)).firstOrNull;
  final textBackground = highlight != null && highlight.a > 0.5 ? highlight : background;

  final result = <MapEntry<String, String>>[];
  var hasColor = false;
  for (final d in declarations) {
    if (d.key == 'color') {
      final color = parseCssColor(d.value);
      if (color != null && contrastRatio(color, textBackground) < _minContrast) continue;
      hasColor = true;
    }
    result.add(d);
  }
  if (!hasColor && highlight != null && highlight.a > 0.5 && highlight.computeLuminance() > 0.4) {
    result.add(const MapEntry('color', _darkText));
  }
  return result.map((d) => '${d.key}: ${d.value}').join('; ');
}

/// WCAG contrast ratio between two colours (1 = same, 21 = black on white).
double contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

/// Parses `#rgb`, `#rrggbb`, `#rrggbbaa`, `rgb(…)`, `rgba(…)`, `black` and `white`; null otherwise.
Color? parseCssColor(String value) {
  final v = value.replaceAll('!important', '').trim().toLowerCase();
  if (v == 'black') return const Color(0xFF000000);
  if (v == 'white') return const Color(0xFFFFFFFF);
  if (v.startsWith('#')) {
    var hex = v.substring(1);
    if (hex.length == 3) hex = hex.split('').map((c) => '$c$c').join();
    if (hex.length == 6) hex = '${hex}ff';
    if (hex.length != 8) return null;
    final n = int.tryParse(hex, radix: 16);
    if (n == null) return null;
    return Color.fromARGB(n & 0xff, (n >> 24) & 0xff, (n >> 16) & 0xff, (n >> 8) & 0xff);
  }
  final m = RegExp(r'^rgba?\(([^)]*)\)$').firstMatch(v);
  if (m == null) return null;
  final parts = m.group(1)!.split(RegExp(r'[\s,/]+')).where((p) => p.isNotEmpty).toList();
  if (parts.length < 3) return null;
  int channel(String p) => p.endsWith('%')
      ? ((double.tryParse(p.substring(0, p.length - 1)) ?? 0) * 2.55).round().clamp(0, 255)
      : (double.tryParse(p) ?? 0).round().clamp(0, 255);
  var alpha = 1.0;
  if (parts.length > 3) {
    final p = parts[3];
    alpha = p.endsWith('%') ? (double.tryParse(p.substring(0, p.length - 1)) ?? 100) / 100 : double.tryParse(p) ?? 1;
  }
  return Color.fromARGB((alpha.clamp(0, 1) * 255).round(), channel(parts[0]), channel(parts[1]), channel(parts[2]));
}
