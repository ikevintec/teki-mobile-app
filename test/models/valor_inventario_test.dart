import 'package:flutter_test/flutter_test.dart';
import 'package:teki_app/src/data/models/teki_model/inventory.dart';
import 'package:teki_app/src/data/models/teki_model/valor_inventario.dart';

void main() {
  test('ValorInventario parsea montos y detecta estimados', () {
    final v = ValorInventario.fromJson({
      'codigoMoneda': 'PEN',
      'valorAcreditado': 100,
      'valorEstimado': 0,
      'valorTotal': 100.5,
      'unidadesPendientes': 2.5,
      'productosPendientes': 1,
      'unidadesFaltantes': 3,
      'productosFaltantes': 1,
      'productosPorRevisar': 2,
    });
    expect(v.valorTotal, 100.5);
    expect(v.productosPorRevisar, 2);
    expect(v.incluyeEstimados, isTrue);
    expect(ValorInventario.fromJson({'valorTotal': 10}).incluyeEstimados, isFalse);
  });

  test('CostoPorRevisar traduce el motivo y deja pasar uno desconocido', () {
    expect(CostoPorRevisar.fromJson({'motivo': 'STOCK_CENTINELA'}).motivoTexto,
        contains('99 999'));
    expect(CostoPorRevisar.fromJson({'motivo': 'OTRO'}).motivoTexto, 'OTRO');
  });

  test('Inventory lee el costo y marca el costo incompleto como la web', () {
    final pendiente = Inventory.fromJson({'id': 1, 'estadoCostoStock': 'PENDIENTE'});
    final sinCosto = Inventory.fromJson({'id': 2, 'estadoCostoStock': 'ESTIMADO'});
    final ok = Inventory.fromJson({
      'id': 3,
      'estadoCostoStock': 'ACREDITADO',
      'costoPromedioUnitario': 4,
      'motivoRevisionCosto': 'COSTO_SOBRE_VENTA',
    });
    expect(pendiente.costoIncompleto, isTrue);
    expect(sinCosto.costoIncompleto, isTrue);
    expect(ok.costoIncompleto, isFalse);
    expect(ok.costoPromedioUnitario, 4.0);
    expect(ok.motivoRevisionCosto, 'COSTO_SOBRE_VENTA');
    expect(Inventory.fromJson({'id': 4}).costoIncompleto, isFalse);
  });
}
