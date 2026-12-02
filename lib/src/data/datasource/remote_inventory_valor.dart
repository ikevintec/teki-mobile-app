import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:teki_app/src/data/models/teki_model/valor_inventario.dart';
import 'package:teki_app/src/domain/datasource/inventory_valor_datasource.dart';
import 'package:teki_app/src/utils/api_client.constant.dart';

/// La tarjeta de valor es opcional: ante un error (o un backend sin estos
/// endpoints) se oculta en silencio en lugar de mostrar un aviso.
class RemoteInventoryValor extends InventoryValorDatasource {
  final Dio dio;

  RemoteInventoryValor({Dio? dio}) : dio = dio ?? ApiClient.dio;

  @override
  Future<ValorInventario?> getValor(Map<String, dynamic> params) async {
    try {
      final response = await dio.get('/inventory/operations/valor', queryParameters: params);
      final data = response.data;
      return data is Map<String, dynamic> ? ValorInventario.fromJson(data) : null;
    } catch (e) {
      if (kDebugMode) debugPrint('Valor del inventario no disponible: $e');
      return null;
    }
  }

  @override
  Future<List<CostoPorRevisar>> getCostosPorRevisar(Map<String, dynamic> params) async {
    final response = await dio.get('/inventory/operations/costos-por-revisar', queryParameters: params);
    final data = response.data;
    return data is List
        ? data.whereType<Map<String, dynamic>>().map(CostoPorRevisar.fromJson).toList()
        : const [];
  }
}
