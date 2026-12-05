import 'package:teki_app/src/data/models/teki_model/currency.dart';

/// Como `CurrencyService.exchange` de la web: pasa por la moneda nacional con el tipo de cambio de cada moneda.
double convertirMoneda(
    double monto, String origen, String destino, List<Currency> monedas) {
  if (origen == destino) return monto;
  double tasa(String codigo) {
    final valor = monedas
        .where((m) => m.codigoMoneda == codigo && (m.tipoCambio ?? 0) > 0)
        .firstOrNull
        ?.tipoCambio;
    if (valor == null) {
      throw TipoCambioFaltante(codigo);
    }
    return valor;
  }

  return monto * tasa(origen) / tasa(destino);
}

class TipoCambioFaltante implements Exception {
  final String moneda;
  const TipoCambioFaltante(this.moneda);

  @override
  String toString() => 'Debe registrar el tipo de cambio para la moneda $moneda';
}
