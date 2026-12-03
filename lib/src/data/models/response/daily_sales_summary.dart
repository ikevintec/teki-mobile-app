/// Resumen de las ventas de un día: cantidad de comprobantes de venta (F/B/NV)
/// y montos por moneda con las notas ya aplicadas, como los totales de la web.
class DailySalesSummary {
  final int totalVentas;
  final List<MontoMonedaVenta> montos;

  const DailySalesSummary({this.totalVentas = 0, this.montos = const []});

  /// Ticket promedio de la moneda [moneda]; 0 si no hay ventas. Null si hubo
  /// ventas en otra moneda: el conteo es de todas y el promedio saldría mezclado.
  double? ticketPromedio(String moneda) {
    if (montos.any((e) => e.moneda != moneda && e.monto != 0)) return null;
    if (totalVentas == 0) return 0;
    final m = montos.where((e) => e.moneda == moneda);
    if (m.isEmpty) return 0;
    return m.first.monto / totalVentas;
  }
}

class MontoMonedaVenta {
  final String moneda;
  final double monto;

  const MontoMonedaVenta({required this.moneda, required this.monto});
}
