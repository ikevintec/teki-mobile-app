import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teki_app/src/data/models/teki_model/config.dart';
import 'package:teki_app/src/data/models/teki_model/office.dart';
import 'package:teki_app/src/data/models/teki_model/product.dart';
import 'package:teki_app/src/data/models/teki_model/product_price.dart';
import 'package:teki_app/src/data/models/teki_model/ticket_detail.dart';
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
              preciosVenta: [ProductPrice(tipoPrecio: 'POR_DEFECTO', precio: 15),
                ProductPrice(tipoPrecio: 'MAYOREO', precio: 8, unidadesMayoreo: 5)]);
            final h = SaleHarness(initial(testLine(), incIgv: incluidos, moneda: moneda).copyWith(
              productsSales: [], tipoComprobante: '03'));
            addTearDown(h.dispose);
            h.ref.session = testSesion.copyWith(config: ConfigCompany(igv: .18,
              preciosIncluidoIgv: incluidos, porcentajeRecargoPorItem: 0, permitirRetornoEnvase: false));
            h.setProductsSales(item, null);
            final divisor = moneda == 'PEN' ? 1 : 4;
            final esperado = (flag == true ? 15 : (incluidos || afectacion == '10' ? 17.7 : 15)) / divisor;
            expect(h.ref.sink.ticket.totalVenta, closeTo(esperado, 1e-8));
            expect(h.ref.sink.ticket.totalIgv ?? 0, closeTo(afectacion == '10' ? esperado - esperado / 1.18 : 0, 1e-8));
            expect(precioCobroCatalogo(item, 15, incluyeIgv: incluidos) / divisor, closeTo(esperado, 1e-8));
            expect(item.igv, flag);
            expect(item.tipoAfectacion, afectacion);
            expect(item.preciosVenta!.first.precio, 15);
            // El importe manual, su moneda y su afectación prevalecen al cambiar cantidad.
            h.setPrecioProductSale(0, 13);
            final manualUnitario = incluidos || afectacion != '10' ? 13.0 : 15.34;
            final costo = h.snapshot.productsSales.single.precioCompraUnitario;
            for (final cantidad in [2.0, 1.5, 6.0]) {
              h.setCantidadProductSale(0, cantidad);
              expect(h.ref.sink.ticket.totalVenta, closeTo(manualUnitario * cantidad, 1e-8));
              expect(h.snapshot.productsSales.single.precioManual, isTrue);
              expect(h.snapshot.productsSales.single.montoOriginal, 13);
              expect(h.snapshot.productsSales.single.monedaOriginal, moneda);
              expect(h.snapshot.productsSales.single.codigoTipoAfectacionIgv, afectacion);
              expect(h.snapshot.productsSales.single.precioCompraUnitario, costo);
            }
            // Repetir el producto y sincronizar el formulario usan la misma regla.
            h.setProductsSales(item, null);
            expect(h.ref.sink.ticket.totalVenta, closeTo(manualUnitario * 7, 1e-8));
            h.syncAllProductsFromForms([{'quantity': 8.0, 'price': 13.0}]);
            expect(h.ref.sink.ticket.totalVenta, closeTo(manualUnitario * 8, 1e-8));
            expect(h.snapshot.productsSales.single.precioManual, isTrue);
          });
        }
      }
    }
  }
  for (final incluidos in [true, false]) {
    for (final moneda in ['PEN', 'USD']) {
      test('tarifa automática sigue mayoreo al cambiar cantidad: incluidos=$incluidos $moneda', () {
        final item = Product(id: 10, moneda: 'PEN', igv: true, tipoAfectacion: '10',
          preciosVenta: [ProductPrice(tipoPrecio: 'POR_DEFECTO', precio: 15),
            ProductPrice(tipoPrecio: 'MAYOREO', precio: 8, unidadesMayoreo: 5)]);
        final h = SaleHarness(initial(testLine(), incIgv: incluidos, moneda: moneda).copyWith(productsSales: []));
        addTearDown(h.dispose);
        h.setProductsSales(item, null);
        final divisor = moneda == 'PEN' ? 1 : 4;
        // La tarifa registrada con IGV cobra lo mismo con o sin «Inc. IGV».
        const minorista = 15.0;
        expect(h.ref.sink.ticket.totalVenta, closeTo(minorista / divisor, 1e-8));
        h.setCantidadProductSale(0, 6);
        expect(h.ref.sink.ticket.totalVenta, closeTo(8 * 6 / divisor, 1e-8));
        expect(h.snapshot.productsSales.single.precioManual, isFalse);
        h.setCantidadProductSale(0, 2);
        expect(h.ref.sink.ticket.totalVenta, closeTo(minorista * 2 / divisor, 1e-8));
      });
    }
  }
  test('línea manual recuperada de JSON conserva importe al cambiar cantidad', () {
    final item = Product(id: 10, moneda: 'PEN', igv: false, tipoAfectacion: '20',
      preciosVenta: [ProductPrice(tipoPrecio: 'POR_DEFECTO', precio: 15)]);
    final original = SaleHarness(initial(testLine()).copyWith(productsSales: []));
    addTearDown(original.dispose);
    original.setProductsSales(item, null);
    original.setPrecioProductSale(0, 13);
    final recuperada = TicketDetail.fromJson(original.snapshot.productsSales.single.toJson());
    final h = SaleHarness(initial(recuperada));
    addTearDown(h.dispose);
    h.setCantidadProductSale(0, 6);
    expect(h.snapshot.productsSales.single.precioManual, isTrue);
    expect(h.ref.sink.ticket.totalVenta, closeTo(78, 1e-8));
    expect(h.ref.sink.ticket.totalIgv ?? 0, 0);
  });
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
