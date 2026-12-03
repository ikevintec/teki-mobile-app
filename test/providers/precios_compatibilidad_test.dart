import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teki_app/src/data/models/teki_model/config.dart';
import 'package:teki_app/src/data/models/teki_model/office.dart';
import 'package:teki_app/src/data/models/teki_model/product.dart';
import 'package:teki_app/src/data/models/teki_model/product_price.dart';
import 'package:teki_app/src/utils/price.dart';
import '../support/envase_sale_fixture.dart';

void main() {
  final originalDebugPrint = debugPrint;
  setUp(() => debugPrint = (String? message, {int? wrapWidth}) {});
  tearDown(() => debugPrint = originalDebugPrint);
  for (final flag in [false, null, true]) {
    for (final afectacion in ['10', '20', '30']) {
      for (final incluidos in [false, true]) {
        for (final moneda in ['PEN', 'USD']) {
          test('catálogo15 flag=$flag afectación=$afectacion incluidos=$incluidos moneda=$moneda', () {
            final item = Product(id: 10, moneda: 'PEN', igv: flag, tipoAfectacion: afectacion,
              preciosVenta: [ProductPrice(tipoPrecio: 'POR_DEFECTO', precio: 15)]);
            final h = SaleHarness(initial(testLine(), incIgv: incluidos, moneda: moneda).copyWith(
              productsSales: [], tipoComprobante: '03'));
            addTearDown(h.dispose);
            h.ref.session = testSesion.copyWith(config: ConfigCompany(igv: .18,
              preciosIncluidoIgv: incluidos, porcentajeRecargoPorItem: 0, permitirRetornoEnvase: false));
            h.setProductsSales(item, null);
            final divisor = moneda == 'PEN' ? 1 : 4;
            final esperado = (incluidos ? (flag == true ? 15 : 17.7) : (afectacion == '10' ? 17.7 : 15)) / divisor;
            expect(h.ref.sink.ticket.totalVenta, closeTo(esperado, 1e-8));
            expect(h.ref.sink.ticket.totalIgv ?? 0, closeTo(afectacion == '10' ? esperado - esperado / 1.18 : 0, 1e-8));
            expect(precioCobroCatalogo(item, 15, incluyeIgv: incluidos) / divisor, closeTo(esperado, 1e-8));
            expect(item.igv, flag);
            expect(item.tipoAfectacion, afectacion);
            expect(item.preciosVenta!.single.precio, 15);
            // La entrada manual usa el importe del cajero, sin aplicar el flag del catálogo.
            h.setCantidadProductSale(0, 2);
            h.setPrecioProductSale(0, 13);
            final manual = incluidos || afectacion != '10' ? 26.0 : 30.68;
            expect(h.ref.sink.ticket.totalVenta, closeTo(manual, 1e-8));
          });
        }
      }
    }
  }
  test('afectación de sede prevalece sin alterar flag ni catálogo', () {
    final item = Product(id: 10, moneda: 'PEN', igv: false, tipoAfectacion: '10',
      preciosVenta: [ProductPrice(tipoPrecio: 'POR_DEFECTO', precio: 15)]);
    final h = SaleHarness(initial(testLine()).copyWith(productsSales: [], tipoComprobante: '03'));
    addTearDown(h.dispose);
    h.ref.session = testSesion.copyWith(office: Office(id: 1, codigoAfectacionPorDefecto: '20'));
    h.setProductsSales(item, null);
    expect(h.snapshot.productsSales.single.codigoTipoAfectacionIgv, '20');
    expect(h.ref.sink.ticket.totalVenta, closeTo(17.7, 1e-8));
    expect(h.ref.sink.ticket.totalIgv ?? 0, 0);
  });
}
