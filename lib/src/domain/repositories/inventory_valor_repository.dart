import 'package:teki_app/src/data/models/teki_model/valor_inventario.dart';

abstract class InventoryValorRepository {
  Future<ValorInventario?> getValor(Map<String, dynamic> params);

  Future<List<CostoPorRevisar>> getCostosPorRevisar(Map<String, dynamic> params);
}
