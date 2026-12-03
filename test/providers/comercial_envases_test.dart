import 'package:flutter_test/flutter_test.dart';
import 'package:teki_app/src/data/models/teki_model/product.dart';
import 'package:teki_app/src/data/models/teki_model/product_price.dart';
import 'package:teki_app/src/domain/distribuidor/contexto_comercial.dart';
import 'package:teki_app/src/providers/sale/products/helpers/ticket_detail_helper.dart';
import '../support/envase_sale_fixture.dart';

void main() {
  const context = ContextoComercial(activo: true, cabecera: 1, tipos: [
    {'id': 1, 'principal': true, 'categoria': 'POR_DEFECTO'},
    {'id': 2, 'categoria': 'MAYOREO'},
  ]);
  final item = Product(id: 10, moneda: 'PEN', tipoAfectacion: '20', igv: true,
    envaseRetornable: true, productoEnvase: Product(id: 2),
    preciosVenta: [
      ProductPrice(tipoPrecio: 'POR_DEFECTO', precio: 28),
      ProductPrice.fromJson({'id': 99, 'tipoPrecio': 'ESPECIAL', 'precio': 1, 'paraCanje': true, 'canalVenta': {'id': 7}}),
      ProductPrice(id: 12, tipoPrecio: 'ESPECIAL', precio: 12, paraCanje: true),
      ProductPrice(id: 10, tipoPrecio: 'MAYOREO', precio: 10, paraCanje: true, unidadesMayoreo: 5),
      ProductPrice(id: 30, tipoPrecio: 'POR_DEFECTO', precio: 30, tipoComercialId: 1),
      ProductPrice(id: 24, tipoPrecio: 'MAYOREO', precio: 24, unidadesMayoreo: 5, tipoComercialId: 2),
    ]);
  test('comerciales activos: minorista, mayoreo y precio manual por cantidad', () {
    final h = SaleHarness(initial(testLine()).copyWith(productsSales: []));
    addTearDown(h.dispose);
    h.ref.session = testSesion.copyWith(comercial: context);
    h.ref.sink.ticket = h.ref.sink.ticket.copyWith(tipoPrecioCabeceraId: 1);
    h.setProductsSales(item.copyWith(envaseRetornable: false), null);
    expect(h.ref.sink.ticket.totalVenta, closeTo(30, 1e-8));
    h.setCantidadProductSale(0, 6);
    expect(h.ref.sink.ticket.totalVenta, closeTo(144, 1e-8));
    h.setCantidadProductSale(0, 2);
    expect(h.ref.sink.ticket.totalVenta, closeTo(60, 1e-8));
    h.setPrecioProductSale(0, 13);
    h.setCantidadProductSale(0, 6);
    expect(h.ref.sink.ticket.totalVenta, closeTo(78, 1e-8));
    expect(h.ref.sink.ticket.totalIgv, 0);
  });
  test('contenido, venta comercial y restablecimiento conservan su propia tarifa', () {
    final h = SaleHarness(initial(testLine()).copyWith(productsSales: []));
    addTearDown(h.dispose);
    h.ref.session = testSesion.copyWith(comercial: context);
    h.ref.sink.ticket = h.ref.sink.ticket.copyWith(tipoPrecioCabeceraId: 1);
    h.setProductsSales(item, null);
    expect(h.snapshot.productsSales.single.productoPrecioId, 12);
    expect(h.snapshot.productsSales.single.tipoComercialId, isNull);
    expect(h.ref.sink.ticket.totalVenta, closeTo(12, 1e-8));

    h.setModoEnvase(0, ModoEnvase.venta);
    expect(h.snapshot.productsSales.single.tipoComercialId, 1);
    expect(h.ref.sink.ticket.totalVenta, closeTo(30, 1e-8));
    h.setCantidadProductSale(0, 6);
    expect(h.snapshot.productsSales.single.tipoComercialId, 2);
    expect(h.ref.sink.ticket.totalVenta, closeTo(144, 1e-8));

    h.setModoEnvase(0, ModoEnvase.prestamo);
    expect(h.snapshot.productsSales.single.prestamoEnvase, isTrue);
    expect(h.snapshot.productsSales.single.productoPrecioId, 10);
    expect(h.snapshot.productsSales.single.tipoComercialId, isNull);
    expect(h.ref.sink.ticket.totalVenta, closeTo(60, 1e-8));
    h.setPrecioProductSale(0, 13);
    h.setModoEnvase(0, ModoEnvase.canje);
    h.setCantidadProductSale(0, 2);
    expect(h.ref.sink.ticket.totalVenta, closeTo(26, 1e-8));
    h.restablecerPrecioEnvase(0);
    expect(h.ref.sink.ticket.totalVenta, closeTo(24, 1e-8));
    expect(h.snapshot.productsSales.single.productoPrecioId, 12);
    expect(h.snapshot.productsSales.single.origenPrecio, 'AUTOMATICO');
    expect(h.snapshot.productsSales.single.precioManual, isFalse);
    h.syncAllProductsFromForms([{'quantity': 2, 'price': 19.0}]);
    expect(h.snapshot.productsSales.single.origenPrecio, 'MANUAL');
    h.setModoEnvase(0, ModoEnvase.venta);
    h.setCantidadProductSale(0, 6);
    expect(h.ref.sink.ticket.totalVenta, closeTo(114, 1e-8));
    expect(h.ref.sink.ticket.totalIgv, 0);
  });
}
