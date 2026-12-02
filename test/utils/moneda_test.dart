import 'package:flutter_test/flutter_test.dart';
import 'package:teki_app/src/data/models/teki_model/currency.dart';
import 'package:teki_app/src/utils/moneda.dart';

void main() {
  final monedas = [
    Currency(codigoMoneda: 'PEN', tipoCambio: 1),
    Currency(codigoMoneda: 'USD', tipoCambio: 3.75),
    Currency(codigoMoneda: 'EUR'),
  ];

  test('misma moneda no convierte', () {
    expect(convertirMoneda(10, 'PEN', 'PEN', const []), 10);
  });

  test('soles a dólares con el tipo de cambio, como la web', () {
    expect(convertirMoneda(37.5, 'PEN', 'USD', monedas), closeTo(10, 1e-9));
    expect(convertirMoneda(10, 'USD', 'PEN', monedas), closeTo(37.5, 1e-9));
  });

  test('sin tipo de cambio avisa qué moneda falta', () {
    expect(
      () => convertirMoneda(10, 'PEN', 'EUR', monedas),
      throwsA(predicate((e) =>
          e.toString() == 'Debe registrar el tipo de cambio para la moneda EUR')),
    );
  });
}
