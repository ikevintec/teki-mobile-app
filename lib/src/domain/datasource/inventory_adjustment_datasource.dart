import 'package:teki_app/src/data/models/response/inventory_adjustment_response.dart';
import 'package:teki_app/src/data/models/teki_model/inventory_adjustment.dart';

abstract class InventoryAdjustmentDatasource {
  Future<InventoryAdjustmentResponse> getAdjustments(
      Map<String, dynamic> params);
  Future<InventoryAdjustment> saveAdjustment(InventoryAdjustment adjustment);
  /// Costo vigente del producto en la sede, en soles y sin IGV; null si no tiene.
  Future<double?> costoActual(int idProducto, int idPuntoVenta);
}
