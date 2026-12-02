import 'package:teki_app/src/data/models/teki_model/valor_inventario.dart';

abstract class InventoryValorDatasource {
  /// Valor al costo de los inventarios filtrados; null si no se pudo obtener.
  Future<ValorInventario?> getValor(Map<String, dynamic> params);

  /// Productos con la referencia de costo fuera de escala.
  Future<List<CostoPorRevisar>> getCostosPorRevisar(Map<String, dynamic> params);
}
