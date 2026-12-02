/// Totales de utilidad por moneda de `/tickets/operations/totales-utilidad` (todo sin IGV).
class TotalUtilidad {
  final String codigoMoneda;
  final double? totalVentas;
  final double? totalCompras;
  final double? ventasConCosto;
  final double? comprasConCosto;
  final int? lineas;
  final int? lineasSinCosto;
  final bool costoProvisional;
  final bool costoPendiente;

  const TotalUtilidad({
    required this.codigoMoneda,
    this.totalVentas,
    this.totalCompras,
    this.ventasConCosto,
    this.comprasConCosto,
    this.lineas,
    this.lineasSinCosto,
    this.costoProvisional = false,
    this.costoPendiente = false,
  });

  factory TotalUtilidad.fromJson(Map<String, dynamic> json) {
    double? d(String k) => (json[k] as num?)?.toDouble();
    int? i(String k) => (json[k] as num?)?.toInt();
    return TotalUtilidad(
      codigoMoneda: json['codigoMoneda'] as String,
      totalVentas: d('totalVentas'),
      totalCompras: d('totalCompras'),
      ventasConCosto: d('ventasConCosto'),
      comprasConCosto: d('comprasConCosto'),
      lineas: i('lineas'),
      lineasSinCosto: i('lineasSinCosto'),
      costoProvisional: json['costoProvisional'] == true,
      costoPendiente: json['costoPendiente'] == true,
    );
  }

  /// Como `resumirUtilidad` de la web: nunca presenta como utilidad del período una resta
  /// donde los costos faltantes valen 0.
  ResumenUtilidad resumir() {
    final sinCosto = lineasSinCosto ?? (costoPendiente ? null : 0);
    final completa = !costoPendiente && sinCosto == 0;
    final base = completa ? totalVentas : ventasConCosto;
    final costo = completa ? (totalCompras ?? 0) : comprasConCosto;
    final utilidad = base == null || costo == null ? null : base - costo;
    return ResumenUtilidad(
      ventasSinIgv: totalVentas,
      completa: completa,
      utilidad: utilidad,
      base: base,
      margen: utilidad != null && base != null && base > 0 ? utilidad / base * 100 : null,
      lineas: lineas,
      lineasSinCosto: sinCosto,
      provisional: costoProvisional,
    );
  }
}

class ResumenUtilidad {
  final double? ventasSinIgv;

  /// true si todas las líneas tienen costo conocido: la utilidad es la del período completo.
  final bool completa;
  final double? utilidad;
  final double? base;
  final double? margen;
  final int? lineas;
  final int? lineasSinCosto;
  final bool provisional;

  const ResumenUtilidad({
    this.ventasSinIgv,
    required this.completa,
    this.utilidad,
    this.base,
    this.margen,
    this.lineas,
    this.lineasSinCosto,
    this.provisional = false,
  });
}
