import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teki_app/src/utils/serie_numero.dart';

void main() {
  test('normaliza como la web', () {
    expect(formatearSerieNumero(' f001 - 000123 '), 'F001-000123');
    expect(formatearSerieNumero('e00'), 'E00');
    expect(formatearSerieNumero('F0011'), 'F001-1');
    expect(formatearSerieNumero('F001-12a34'), 'F001-1234');
    expect(formatearSerieNumero('F001-1234567890'), 'F001-12345678');
  });

  test('patrón serie-número', () {
    expect(patronSerieNumero.hasMatch('F001-123'), isTrue);
    expect(patronSerieNumero.hasMatch('F001'), isFalse);
    expect(patronSerieNumero.hasMatch('F01-123'), isFalse);
  });

  test('el formatter deja el cursor al final', () {
    final r = SerieNumeroFormatter().formatEditUpdate(
      TextEditingValue.empty,
      const TextEditingValue(text: 'f0011', selection: TextSelection.collapsed(offset: 5)),
    );
    expect(r.text, 'F001-1');
    expect(r.selection.baseOffset, 6);
  });
}
