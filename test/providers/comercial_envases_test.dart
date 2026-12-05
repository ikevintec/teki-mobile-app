import 'package:flutter_test/flutter_test.dart';
import 'package:teki_app/src/data/models/teki_model/config.dart';
import 'package:teki_app/src/data/models/teki_model/product.dart';
import 'package:teki_app/src/data/models/teki_model/product_price.dart';
import 'package:teki_app/src/data/models/teki_model/ticket_detail.dart';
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
  test('canje tradicional ignora canales exclusivos y umbrales inválidos', () {
    final h = SaleHarness(initial(testLine()).copyWith(productsSales: []));
    addTearDown(h.dispose);
    final catalogo = item.copyWith(preciosVenta: [
      ...item.preciosVenta!,
      ProductPrice(tipoPrecio: 'MAYOREO', precio: 2, paraCanje: true),
      ProductPrice(tipoPrecio: 'MAYOREO', precio: 3, paraCanje: true, unidadesMayoreo: 0),
    ]);
    h.setProductsSales(catalogo, null);
    expect(h.ref.sink.ticket.totalVenta, closeTo(12, 1e-8));
    h.setCantidadProductSale(0, 5);
    expect(h.ref.sink.ticket.totalVenta, closeTo(50, 1e-8));
  });

  test('canje manual sin tipo o tarifa conserva importe al reconstruir el borrador', () {
    final h = SaleHarness(initial(testLine()).copyWith(productsSales: []));
    addTearDown(h.dispose);
    h.ref.session = testSesion.copyWith(comercial: context);
    h.agregarProductoConPrecioManual(item, 19);
    final manual = h.snapshot.productsSales.single;
    expect(manual.toJson()['origenPrecio'], 'MANUAL');
    expect(manual.tipoComercialId, isNull);
    expect(manual.productoPrecioId, isNull);

    h.setProductsSaleEntity([manual.copyWith(precioManual: false)], conservarPactos: false);
    h.setModoEnvase(0, ModoEnvase.prestamo);
    h.setCantidadProductSale(0, 6);
    expect(h.ref.sink.ticket.totalVenta, closeTo(114, 1e-8));
    h.restablecerPrecioEnvase(0);
    expect(h.snapshot.productsSales.single.origenPrecio, 'AUTOMATICO');
    expect(h.ref.sink.ticket.totalVenta, closeTo(60, 1e-8));
  });

  test('una venta guardada conserva el origen automático y aplica el nuevo tramo', () {
    final h = SaleHarness(initial(testLine()).copyWith(productsSales: []));
    addTearDown(h.dispose);
    h.ref.session = testSesion.copyWith(comercial: context);
    h.setProductsSales(item, null);
    final guardado = h.snapshot.productsSales.single;
    h.setProductsSaleEntity([guardado]);
    expect(h.snapshot.productsSales.single.origenPrecio, 'AUTOMATICO');
    h.setCantidadProductSale(0, 5);
    expect(h.ref.sink.ticket.totalVenta, closeTo(50, 1e-8));
    expect(h.snapshot.productsSales.single.productoPrecioId, 10);

    h.setPrecioProductSale(0, 19);
    h.setProductsSaleEntity([h.snapshot.productsSales.single]);
    h.setCantidadProductSale(0, 2);
    expect(h.snapshot.productsSales.single.origenPrecio, 'MANUAL');
    expect(h.ref.sink.ticket.totalVenta, closeTo(38, 1e-8));
  });

  test('aplicar una tarifa tradicional no registra una edición manual', () {
    final h = SaleHarness(initial(testLine()).copyWith(productsSales: []));
    addTearDown(h.dispose);
    h.setProductsSales(item, null);
    h.applySpecificPrice(0, 21);
    h.syncAllProductsFromForms([{'quantity': 1, 'price': 21.0}]);
    expect(h.snapshot.productsSales.single.origenPrecio, 'ACCIONES');
    h.setCantidadProductSale(0, 5);
    expect(h.ref.sink.ticket.totalVenta, closeTo(105, 1e-8));
  });

  for (final desdeCatalogo in [false, true]) {
    test('el manual neto conserva importe al convertir y volver (catálogo=$desdeCatalogo)', () {
      final h = SaleHarness(initial(testLine(), incIgv: false).copyWith(productsSales: []));
      addTearDown(h.dispose);
      final producto = item.copyWith(envaseRetornable: false, tipoAfectacion: '10', igv: false);
      if (desdeCatalogo) {
        h.setProductsSales(producto, null);
        h.setPrecioProductSale(0, 100);
      } else {
        h.agregarProductoConPrecioManual(producto, 100);
      }
      h.setCurrency('USD');
      expect(h.snapshot.productsSales.single.valorUnitario, closeTo(25, 1e-8));
      expect(h.ref.sink.ticket.totalIgv, closeTo(4.5, 1e-8));
      expect(h.ref.sink.ticket.totalVenta, closeTo(29.5, 1e-8));
      h.setIncIgv(true);
      h.setCurrency('PEN');
      expect(h.ref.sink.ticket.totalVenta, closeTo(118, 1e-8));
      h.setIncIgv(false);
      h.setCurrency('USD');
      expect(h.snapshot.productsSales.single.valorUnitario, closeTo(25, 1e-8));
      h.setCantidadProductSale(0, 5);
      expect(h.snapshot.productsSales.single.origenPrecio, 'MANUAL');
      expect(h.ref.sink.ticket.totalVenta, closeTo(147.5, 1e-8));
    });
  }

  test('la tarifa tradicional conserva su moneda de catálogo', () {
    final h = SaleHarness(initial(testLine(), moneda: 'USD').copyWith(productsSales: []));
    addTearDown(h.dispose);
    h.setProductsSales(item.copyWith(envaseRetornable: false), null);
    h.applySpecificPrice(0, 20);
    expect(h.snapshot.productsSales.single.precioVentaUnitario, closeTo(5, 1e-8));
    h.setCurrency('PEN');
    expect(h.snapshot.productsSales.single.precioVentaUnitario, closeTo(20, 1e-8));
  });

  test('la tarifa tradicional de producto gravado conserva base neta e IGV', () {
    final h = SaleHarness(initial(testLine(), incIgv: false).copyWith(productsSales: []));
    addTearDown(h.dispose);
    h.setProductsSales(item.copyWith(envaseRetornable: false, tipoAfectacion: '10', igv: false), null);
    h.applySpecificPrice(0, 100);
    expect(h.snapshot.productsSales.single.valorUnitario, closeTo(100, 1e-8));
    expect(h.snapshot.productsSales.single.precioVentaUnitario, closeTo(118, 1e-8));
    final guardado = h.snapshot.productsSales.single;
    final reabierto = TicketDetail.fromJson({...guardado.toJson(), 'montoOriginal': null, 'producto': guardado.producto?.toJson()});
    h.setProductsSaleEntity([reabierto], monedaOrigen: 'PEN');
    h.setCurrency('USD');
    expect(h.snapshot.productsSales.single.valorUnitario, closeTo(25, 1e-8));
  });

  test('sincronizar el formulario conserva la tarifa neta elegida al cambiar moneda', () {
    final h = SaleHarness(initial(testLine(), incIgv: false).copyWith(productsSales: []));
    addTearDown(h.dispose);
    h.setProductsSales(item.copyWith(envaseRetornable: false, tipoAfectacion: '10', igv: false), null);
    h.applySpecificPrice(0, 100);
    h.syncAllProductsFromForms([{'quantity': 1, 'price': 100.0, 'description': 'Descripción editada'}]);
    expect(h.snapshot.productsSales.single.origenPrecio, 'ACCIONES');
    h.setCurrency('USD');
    expect(h.snapshot.productsSales.single.valorUnitario, closeTo(25, 1e-8));
    expect(h.ref.sink.ticket.totalVenta, closeTo(29.5, 1e-8));
    h.syncAllProductsFromForms([{'quantity': 1, 'price': 25.0}]);
    expect(h.snapshot.productsSales.single.monedaOriginal, 'PEN');
    h.setCurrency('PEN');
    expect(h.snapshot.productsSales.single.valorUnitario, closeTo(100, 1e-8));

    h.syncAllProductsFromForms([{'quantity': 1, 'price': 80.0}]);
    expect(h.snapshot.productsSales.single.origenPrecio, 'MANUAL');
    h.setCurrency('USD');
    expect(h.snapshot.productsSales.single.valorUnitario, closeTo(20, 1e-8));
  });

  test('el catálogo tradicional conserva mayoreo automático tras sincronizar y cambiar moneda', () {
    final h = SaleHarness(initial(testLine()).copyWith(productsSales: []));
    addTearDown(h.dispose);
    h.setProductsSales(item.copyWith(envaseRetornable: false, preciosVenta: [
      ProductPrice(tipoPrecio: 'POR_DEFECTO', precio: 28),
      ProductPrice(tipoPrecio: 'MAYOREO', precio: 24, unidadesMayoreo: 5),
    ]), null);
    h.syncAllProductsFromForms([{'quantity': 1, 'price': 28.0}]);
    h.setCurrency('USD');
    expect(h.snapshot.productsSales.single.precioVentaUnitario, closeTo(7, 1e-8));
    h.setCantidadProductSale(0, 5);
    expect(h.snapshot.productsSales.single.precioVentaUnitario, closeTo(6, 1e-8));
    expect(h.ref.sink.ticket.totalVenta, closeTo(30, 1e-8));
    h.setCantidadProductSale(0, 1);
    expect(h.snapshot.productsSales.single.precioVentaUnitario, closeTo(7, 1e-8));
  });

  test('la tarifa tradicional exonerada conserva el cobro histórico sin tributar', () {
    final h = SaleHarness(initial(testLine(), incIgv: false).copyWith(productsSales: []));
    addTearDown(h.dispose);
    h.setProductsSales(item.copyWith(envaseRetornable: false, igv: false), null);
    h.applySpecificPrice(0, 20);
    expect(h.ref.sink.ticket.totalVenta, closeTo(23.6, 1e-8));
    expect(h.ref.sink.ticket.totalIgv, 0);
    h.setCurrency('USD');
    expect(h.ref.sink.ticket.totalVenta, closeTo(5.9, 1e-8));
    expect(h.ref.sink.ticket.totalIgv, 0);
  });

  test('un canje automático tradicional reaplica mayoreo al editar la venta', () {
    final h = SaleHarness(initial(testLine()).copyWith(productsSales: []));
    addTearDown(h.dispose);
    h.setProductsSales(item, null);
    final guardado = h.snapshot.productsSales.single;
    h.setProductsSaleEntity([guardado], monedaOrigen: 'PEN');
    h.setCantidadProductSale(0, 5);
    expect(h.ref.sink.ticket.totalVenta, closeTo(50, 1e-8));
    expect(h.snapshot.productsSales.single.origenPrecio, 'AUTOMATICO');
  });

  for (final moneda in ['PEN', 'USD']) {
    test('una tarifa comercial distinta se convierte al aplicar en $moneda', () {
      final h = SaleHarness(initial(testLine(), incIgv: false, moneda: moneda).copyWith(productsSales: []));
      addTearDown(h.dispose);
      h.ref.session = testSesion.copyWith(comercial: context);
      h.ref.sink.ticket = h.ref.sink.ticket.copyWith(tipoPrecioCabeceraId: 1);
      final tarifa = ProductPrice(id: 41, tipoComercialId: 2, tipoPrecio: 'MAYOREO', precio: 118, unidadesMayoreo: 5);
      final inicial = ProductPrice(id: 42, tipoComercialId: 1, tipoPrecio: 'POR_DEFECTO', precio: 130);
      h.setProductsSales(item.copyWith(
        envaseRetornable: false, tipoAfectacion: '10', igv: true, preciosVenta: [inicial, tarifa],
      ), null);
      expect(h.snapshot.productsSales.single.productoPrecioId, inicial.id);
      h.precioComercial(0, tarifa);
      if (moneda == 'PEN') {
        expect(h.snapshot.productsSales.single.valorUnitario, closeTo(100, 1e-8));
        h.syncAllProductsFromForms([{'quantity': 1, 'price': 100.0}]);
        h.setCurrency('USD');
      }
      final linea = h.snapshot.productsSales.single;
      expect(linea.valorUnitario, closeTo(25, 1e-8));
      expect(h.ref.sink.ticket.totalVenta, closeTo(29.5, 1e-8));
      expect(linea.tipoComercialId, 2);
      expect(linea.productoPrecioId, 41);
      expect(linea.origenPrecio, 'ACCIONES');
      h.setCurrency('PEN');
      expect(h.snapshot.productsSales.single.valorUnitario, closeTo(100, 1e-8));
      expect(h.ref.sink.ticket.totalVenta, closeTo(118, 1e-8));
    });
  }

  for (final tarifaElegida in [false, true]) {
    test('canje gravado conserva importe al alternar IGV y moneda (elegida=$tarifaElegida)', () {
      final h = SaleHarness(initial(testLine()).copyWith(productsSales: []));
      addTearDown(h.dispose);
      h.setProductsSales(item.copyWith(tipoAfectacion: '10'), null);
      if (tarifaElegida) h.applySpecificPrice(0, 12);
      expect(h.ref.sink.ticket.totalVenta, closeTo(12, 1e-8));
      h.setIncIgv(false);
      expect(h.ref.sink.ticket.totalVenta, closeTo(12, 1e-8));
      h.setCurrency('USD');
      expect(h.ref.sink.ticket.totalVenta, closeTo(3, 1e-8));
      h.setIncIgv(true);
      h.setCurrency('PEN');
      expect(h.ref.sink.ticket.totalVenta, closeTo(12, 1e-8));
    });
  }

  test('mayoreo automático de producto gravado mantiene base y total al cambiar moneda', () {
    final h = SaleHarness(initial(testLine(), incIgv: false).copyWith(productsSales: []));
    addTearDown(h.dispose);
    h.setProductsSales(item.copyWith(
      envaseRetornable: false, tipoAfectacion: '10', igv: false,
      preciosVenta: [
        ProductPrice(tipoPrecio: 'POR_DEFECTO', precio: 100),
        ProductPrice(tipoPrecio: 'MAYOREO', precio: 80, unidadesMayoreo: 5),
      ],
    ), null);
    h.setCantidadProductSale(0, 5);
    expect(h.snapshot.productsSales.single.valorUnitario, closeTo(80, 1e-8));
    expect(h.ref.sink.ticket.totalVenta, closeTo(472, 1e-8));
    h.setCurrency('USD');
    expect(h.snapshot.productsSales.single.valorUnitario, closeTo(20, 1e-8));
    expect(h.ref.sink.ticket.totalVenta, closeTo(118, 1e-8));
    h.setCantidadProductSale(0, 1);
    expect(h.snapshot.productsSales.single.valorUnitario, closeTo(25, 1e-8));
    h.setCurrency('PEN');
    expect(h.ref.sink.ticket.totalVenta, closeTo(118, 1e-8));
  });

  test('cambiar la afectación de un canje en modo neto conserva la base al convertir', () {
    final h = SaleHarness(initial(testLine(), incIgv: false).copyWith(productsSales: []));
    addTearDown(h.dispose);
    h.setProductsSales(item.copyWith(tipoAfectacion: '10'), null);
    h.applySpecificPrice(0, 11.8);
    h.setAfectacionIgvProductSale(0, '20');
    h.setCurrency('USD');
    expect(h.ref.sink.ticket.totalVenta, closeTo(2.5, 1e-8));
    expect(h.ref.sink.ticket.totalIgv, 0);
    h.setAfectacionIgvProductSale(0, '10');
    h.setCurrency('PEN');
    expect(h.ref.sink.ticket.totalVenta, closeTo(11.8, 1e-8));
  });

  for (final cambiaMoneda in [true, false]) {
    test('alta de catálogo conserva el precio al alternar IGV (cambia moneda=$cambiaMoneda)', () {
      final h = SaleHarness(initial(testLine()).copyWith(productsSales: []));
      addTearDown(h.dispose);
      final producto = item.copyWith(
        envaseRetornable: false, tipoAfectacion: '10', igv: true,
        preciosVenta: [ProductPrice(tipoPrecio: 'POR_DEFECTO', precio: 118)],
      );
      h.setProductsSales(producto, null);
      expect(h.ref.sink.ticket.totalVenta, closeTo(118, 1e-8));
      h.setIncIgv(false);
      expect(h.snapshot.productsSales.first.valorUnitario, closeTo(100, 1e-8));
      if (cambiaMoneda) {
        h.setCurrency('USD');
        expect(h.snapshot.productsSales.first.valorUnitario, closeTo(25, 1e-8));
        expect(h.ref.sink.ticket.totalVenta, closeTo(29.5, 1e-8));
        h.setIncIgv(true);
        h.setCurrency('PEN');
      } else {
        h.setProductsSales(producto.copyWith(id: 11), null);
        expect(h.snapshot.productsSales, hasLength(2));
      }
      expect(h.snapshot.productsSales.first.precioVentaUnitario, closeTo(118, 1e-8));
      expect(h.snapshot.productsSales.first.valorUnitario, closeTo(100, 1e-8));
    });
  }

  for (final incluidos in [true, false]) {
    test('aplicar la misma tarifa comercial conserva un solo recargo (IGV incluido=$incluidos)', () {
      final h = SaleHarness(initial(testLine(), incIgv: incluidos).copyWith(productsSales: []));
      addTearDown(h.dispose);
      h.ref.session = testSesion.copyWith(
        comercial: context,
        config: ConfigCompany(igv: .18, porcentajeRecargoPorItem: 10, porcentajeRetencion: 0),
      );
      h.ref.sink.ticket = h.ref.sink.ticket.copyWith(tipoPrecioCabeceraId: 1);
      final tarifa = ProductPrice(
        id: 41, tipoComercialId: 1, tipoPrecio: 'POR_DEFECTO', precio: 128,
      );
      h.setProductsSales(item.copyWith(
        envaseRetornable: false, tipoAfectacion: '10', igv: incluidos, preciosVenta: [tarifa],
      ), null);
      final inicial = h.ref.sink.ticket;
      h.precioComercial(0, tarifa);
      expect(h.ref.sink.ticket.totalVenta, closeTo(inicial.totalVenta!, 1e-8));
      expect(h.ref.sink.ticket.totalIgv, closeTo(inicial.totalIgv!, 1e-8));
      expect(h.ref.sink.ticket.otrosCargos, closeTo(inicial.otrosCargos!, 1e-8));
      expect(h.snapshot.productsSales.single.productoPrecioId, 41);
    });
  }

  for (final recargo in [0.0, 10.0]) {
    for (final accion in ['reaplicar', 'cantidad', 'formulario', 'agregar']) {
      test('misma tarifa en modo neto conserva unitario al $accion con recargo $recargo', () {
        final h = SaleHarness(initial(testLine(), incIgv: false).copyWith(productsSales: []));
        addTearDown(h.dispose);
        h.ref.session = testSesion.copyWith(
          comercial: context,
          config: ConfigCompany(igv: .18, porcentajeRecargoPorItem: recargo, porcentajeRetencion: 0),
        );
        h.ref.sink.ticket = h.ref.sink.ticket.copyWith(tipoPrecioCabeceraId: 1);
        final tarifa = ProductPrice(
          id: 41, tipoComercialId: 1, tipoPrecio: 'POR_DEFECTO', precio: recargo == 0 ? 118 : 128,
        );
        final producto = item.copyWith(
          envaseRetornable: false, tipoAfectacion: '10', igv: true, preciosVenta: [tarifa],
        );
        h.setProductsSales(producto, null);
        final detalle = h.snapshot.productsSales.single;
        final ticket = h.ref.sink.ticket;
        // «Inc. IGV» apagado no cambia el cobro: la tarifa ya es el precio final.
        final totalUnitario = recargo == 0 ? 118.0 : 128.0;
        expect(ticket.totalVenta, closeTo(totalUnitario, 1e-8));

        final cantidad = accion == 'reaplicar' ? 1 : 2;
        switch (accion) {
          case 'reaplicar':
            h.precioComercial(0, tarifa);
          case 'cantidad':
            h.setCantidadProductSale(0, 2);
          case 'formulario':
            h.syncAllProductsFromForms([{'quantity': 2, 'price': detalle.valorUnitario}]);
          case 'agregar':
            h.setProductsSales(producto, null);
        }

        final actualizado = h.snapshot.productsSales.single;
        final resultado = h.ref.sink.ticket;
        expect(actualizado.cantidad, cantidad);
        expect(actualizado.productoPrecioId, tarifa.id);
        expect(actualizado.origenPrecio, accion == 'reaplicar' ? 'ACCIONES' : 'AUTOMATICO');
        expect(actualizado.codigoTipoAfectacionIgv, '10');
        expect(actualizado.valorUnitario, closeTo(detalle.valorUnitario!, 1e-8));
        expect(actualizado.precioVentaUnitario, closeTo(detalle.precioVentaUnitario!, 1e-8));
        expect(resultado.totalVenta, closeTo(totalUnitario * cantidad, 1e-8));
        expect(resultado.totalIgv, closeTo(ticket.totalIgv! * cantidad, 1e-8));
        expect(resultado.otrosCargos, closeTo(ticket.otrosCargos! * cantidad, 1e-8));
      });
    }
  }

  for (final comercial in [false, true]) {
    for (final recargo in [0.0, 10.0]) {
      for (final cambiarVista in [false, true]) {
        test('recupera la tarifa inicial al volver del mayoreo: comercial=$comercial recargo=$recargo cambiarVista=$cambiarVista', () {
          final h = SaleHarness(initial(testLine(), incIgv: false).copyWith(productsSales: []));
          addTearDown(h.dispose);
          h.ref.session = testSesion.copyWith(
            comercial: comercial ? context : null,
            config: ConfigCompany(igv: .18, porcentajeRecargoPorItem: recargo, porcentajeRetencion: 0),
          );
          if (comercial) h.ref.sink.ticket = h.ref.sink.ticket.copyWith(tipoPrecioCabeceraId: 1);
          final producto = item.copyWith(
            envaseRetornable: false, tipoAfectacion: '10', igv: true, preciosVenta: [
              ProductPrice(
                id: 41, tipoComercialId: comercial ? 1 : null, tipoPrecio: 'POR_DEFECTO',
                precio: recargo == 0 ? 118 : 128,
              ),
              ProductPrice(
                id: 42, tipoComercialId: comercial ? 2 : null, tipoPrecio: 'MAYOREO',
                unidadesMayoreo: 5, precio: 80,
              ),
            ],
          );
          h.setProductsSales(producto, null);
          final lineaInicial = h.snapshot.productsSales.single;
          final ticketInicial = h.ref.sink.ticket;
          final totalInicial = recargo == 0 ? 118.0 : 128.0;
          expect(ticketInicial.totalVenta, closeTo(totalInicial, 1e-8));

          h.setCantidadProductSale(0, 5);
          expect(h.snapshot.productsSales.single.productoPrecioId, comercial ? 42 : null);
          expect(h.ref.sink.ticket.totalVenta, closeTo(400, 1e-8));
          if (cambiarVista) {
            h.setIncIgv(true);
            h.setCurrency('USD');
            expect(h.ref.sink.ticket.totalVenta, closeTo(100, 1e-8));
          }

          h.setCantidadProductSale(0, 1);
          final restaurada = h.snapshot.productsSales.single;
          final divisor = cambiarVista ? 4 : 1;
          expect(restaurada.cantidad, 1);
          expect(restaurada.productoPrecioId, comercial ? 41 : null);
          expect(restaurada.codigoTipoAfectacionIgv, '10');
          expect(restaurada.precioManual, isFalse);
          expect(restaurada.valorUnitario, closeTo(lineaInicial.valorUnitario! / divisor, 1e-8));
          expect(restaurada.precioVentaUnitario, closeTo(lineaInicial.precioVentaUnitario! / divisor, 1e-8));
          expect(h.ref.sink.ticket.totalVenta, closeTo(totalInicial / divisor, 1e-8));
          expect(h.ref.sink.ticket.totalIgv, closeTo(ticketInicial.totalIgv! / divisor, 1e-8));
          expect(h.ref.sink.ticket.otrosCargos, closeTo(ticketInicial.otrosCargos! / divisor, 1e-8));
        });
      }
    }
  }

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
