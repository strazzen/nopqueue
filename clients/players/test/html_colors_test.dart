import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nopqueue_players/core/html_colors.dart';

void main() {
  const dark = Color(0xFF1B1F2E);
  const light = Color(0xFFFFFFFF);

  test('pasted almost-black text loses its colour in dark mode, keeps it in light mode', () {
    const html = '<p><span style="color: rgba(5, 5, 5, 1)">Ciao</span></p>';
    expect(adaptHtmlColors(html, dark), '<p><span>Ciao</span></p>');
    expect(adaptHtmlColors(html, light), html);
  });

  test('readable colours and other styles stay', () {
    const html = '<p style="text-align: center"><span style="color: #dc2626">Rosso</span></p>';
    expect(adaptHtmlColors(html, dark), html);
  });

  test('white text disappears on a light background', () {
    expect(adaptHtmlColors('<span style="color: #fff; text-align: left">x</span>', light),
        '<span style="text-align: left">x</span>');
  });

  test('text on a light highlight gets a dark colour', () {
    expect(adaptHtmlColors('<mark style="background-color: #fef08a">x</mark>', dark),
        '<mark style="background-color: #fef08a; color: #111827">x</mark>');
  });

  test('parses css colours', () {
    expect(parseCssColor('#000'), const Color(0xFF000000));
    expect(parseCssColor('rgb(255, 0, 0)'), const Color(0xFFFF0000));
    expect(parseCssColor('rgba(0, 0, 255, 0.5)')!.a, closeTo(0.5, 0.01));
    expect(parseCssColor('var(--x)'), isNull);
  });
}
