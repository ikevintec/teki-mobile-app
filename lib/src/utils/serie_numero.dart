import 'package:flutter/services.dart';

/// Serie de 4 caracteres (letras o dígitos) y número de hasta 8 dígitos, como los emite SUNAT: F001-123.
final patronSerieNumero = RegExp(r'^[A-Z0-9]{4}-\d{1,8}$');

/// Como `formatearSerieNumero` de la web: " f001 - 000123 " queda "F001-000123".
String formatearSerieNumero(String valor) {
  final limpio = valor.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
  final serie = limpio.length > 4 ? limpio.substring(0, 4) : limpio;
  var numero = limpio.length > 4 ? limpio.substring(4).replaceAll(RegExp(r'\D'), '') : '';
  if (numero.length > 8) numero = numero.substring(0, 8);
  return numero.isEmpty ? serie : '$serie-$numero';
}

/// Máscara mientras se escribe o pega; el cursor queda al final.
class SerieNumeroFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final texto = formatearSerieNumero(newValue.text);
    if (texto == newValue.text) return newValue;
    return TextEditingValue(
      text: texto,
      selection: TextSelection.collapsed(offset: texto.length),
    );
  }
}
