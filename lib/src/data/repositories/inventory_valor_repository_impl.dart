import 'package:teki_app/src/data/datasource/remote_inventory_valor.dart';
import 'package:teki_app/src/data/models/teki_model/valor_inventario.dart';
import 'package:teki_app/src/domain/datasource/inventory_valor_datasource.dart';
import 'package:teki_app/src/domain/repositories/inventory_valor_repository.dart';

class InventoryValorRepositoryImpl extends InventoryValorRepository {
  final InventoryValorDatasource datasource;

  InventoryValorRepositoryImpl({InventoryValorDatasource? datasource})
      : datasource = datasource ?? RemoteInventoryValor();

  @override
  Future<ValorInventario?> getValor(Map<String, dynamic> params) => datasource.getValor(params);

  @override
  Future<List<CostoPorRevisar>> getCostosPorRevisar(Map<String, dynamic> params) =>
      datasource.getCostosPorRevisar(params);
}
