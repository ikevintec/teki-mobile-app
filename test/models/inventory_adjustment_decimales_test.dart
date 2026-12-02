import 'package:flutter_test/flutter_test.dart';
import 'package:teki_app/src/data/models/teki_model/batch_product.dart';
import 'package:teki_app/src/data/models/teki_model/inventory_adjustment_detail.dart';
import 'package:teki_app/src/utils/formats.dart';

void main() {
  group('Ajuste de inventario con lotes', () {
    test('la cantidad del lote viaja con sus decimales', () {
      final json = InventoryAdjustmentDetail(cantidad: 2.5, lotes: [BatchProduct(id: 1, cantidad: 2.5)]).toJson();
      expect((json['lotes'] as List).first['cantidad'], 2.5);
    });

    test('una cantidad entera del lote viaja como entero', () {
      final json = InventoryAdjustmentDetail(cantidad: 3, lotes: [BatchProduct(id: 1, cantidad: 3)]).toJson();
      expect((json['lotes'] as List).first['cantidad'], 3);
    });

    test('sin cantidad el lote sigue enviando 1', () {
      final json = InventoryAdjustmentDetail(cantidad: 1, lotes: [BatchProduct(id: 1)]).toJson();
      expect((json['lotes'] as List).first['cantidad'], 1);
    });
  });

  group('formatCantidad', () {
    test('muestra hasta 4 decimales sin ceros a la derecha', () {
      expect(formatCantidad(10.3115), '10.3115');
      expect(formatCantidad(11.3115), '11.3115');
      expect(formatCantidad(2.5), '2.5');
      expect(formatCantidad(7), '7');
      expect(formatCantidad(0.31), '0.31');
      expect(formatCantidad(10.31149999), '10.3115');
    });
  });
}
