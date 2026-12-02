double? _toDouble(dynamic v) => v is num ? v.toDouble() : null;

/// Valor al costo (PEN, sin IGV recuperable) de los inventarios filtrados.
/// Espeja `ValorInventarioDto` del backend.
class ValorInventario {
  final String codigoMoneda;
  final double valorAcreditado;
  final double valorEstimado;
  final double valorTotal;
  final double unidadesPendientes;
  final int productosPendientes;
  final double unidadesFaltantes;
  final int productosFaltantes;
  final int productosPorRevisar;

  const ValorInventario({
    this.codigoMoneda = 'PEN',
    this.valorAcreditado = 0,
    this.valorEstimado = 0,
    this.valorTotal = 0,
    this.unidadesPendientes = 0,
    this.productosPendientes = 0,
    this.unidadesFaltantes = 0,
    this.productosFaltantes = 0,
    this.productosPorRevisar = 0,
  });

  factory ValorInventario.fromJson(Map<String, dynamic> json) =>
      ValorInventario(
        codigoMoneda: json['codigoMoneda'] as String? ?? 'PEN',
        valorAcreditado: _toDouble(json['valorAcreditado']) ?? 0,
        valorEstimado: _toDouble(json['valorEstimado']) ?? 0,
        valorTotal: _toDouble(json['valorTotal']) ?? 0,
        unidadesPendientes: _toDouble(json['unidadesPendientes']) ?? 0,
        productosPendientes: (json['productosPendientes'] as num?)?.toInt() ?? 0,
        unidadesFaltantes: _toDouble(json['unidadesFaltantes']) ?? 0,
        productosFaltantes: (json['productosFaltantes'] as num?)?.toInt() ?? 0,
        productosPorRevisar: (json['productosPorRevisar'] as num?)?.toInt() ?? 0,
      );

  /// Como la web: el total puede estar incompleto si hay estimados o unidades sin costo.
  bool get incluyeEstimados => valorEstimado > 0 || unidadesPendientes > 0;
}

/// Situación de costo que filtra la lista (mismo criterio que la tarjeta).
enum SituacionCostoInventario {
  sinCosto('SIN_COSTO', 'productos sin costo'),
  stockNegativo('STOCK_NEGATIVO', 'productos con stock negativo');

  final String api;
  final String etiqueta;
  const SituacionCostoInventario(this.api, this.etiqueta);
}

const motivosCostoPorRevisar = {
  'COSTO_SOBRE_VENTA': 'El costo supera 1.5 veces el precio de venta',
  'COMPRA_CATALOGO_DESFASADOS':
      'Compra y catálogo difieren más de 5 veces (¿presentación o factor?)',
  'STOCK_CENTINELA': 'Stock de 99 999 o más (¿servicio registrado como artículo?)',
};

/// Producto cuya referencia de costo se descartó por estar fuera de escala.
class CostoPorRevisar {
  final int? idInventario;
  final int? idProducto;
  final String? codigo;
  final String nombre;
  final double stock;
  final double? factor;
  final double? costoCompraPen;
  final double? costoCatalogoPen;
  final double? precioVentaPen;
  final String? motivo;

  const CostoPorRevisar({
    this.idInventario,
    this.idProducto,
    this.codigo,
    this.nombre = '',
    this.stock = 0,
    this.factor,
    this.costoCompraPen,
    this.costoCatalogoPen,
    this.precioVentaPen,
    this.motivo,
  });

  factory CostoPorRevisar.fromJson(Map<String, dynamic> json) =>
      CostoPorRevisar(
        idInventario: (json['idInventario'] as num?)?.toInt(),
        idProducto: (json['idProducto'] as num?)?.toInt(),
        codigo: json['codigo'] as String?,
        nombre: json['nombre'] as String? ?? '',
        stock: _toDouble(json['stock']) ?? 0,
        factor: _toDouble(json['factor']),
        costoCompraPen: _toDouble(json['costoCompraPen']),
        costoCatalogoPen: _toDouble(json['costoCatalogoPen']),
        precioVentaPen: _toDouble(json['precioVentaPen']),
        motivo: json['motivo'] as String?,
      );

  String get motivoTexto => motivosCostoPorRevisar[motivo] ?? motivo ?? '';
}
