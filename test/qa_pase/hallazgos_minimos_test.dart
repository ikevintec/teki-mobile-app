// QA adversarial: casos mínimos de los hallazgos (uno por prueba, sin bucles).
// Producto gravado igv=true, PEN, tarifa S/118, mayoreo 5 uds a S/80, sin recargo.
import 'package:flutter_test/flutter_test.dart';
import 'package:teki_app/src/data/models/teki_model/product_price.dart';
import 'qa_soporte.dart';

void main() {
  silenciarLogs();
  double total(SaleHarness h) => h.ref.sink.ticket.totalVenta!;

  test('H1 tradicional, sin Inc. IGV: aplicar en el selector la misma tarifa del alta conserva S/118', () {
    final h = venta(incIgv: false);
    h.setProductsSales(historico(), null);
    expect(total(h), closeTo(118, 1e-6)); // la tarifa es el cobro
    h.applySpecificPrice(0, 118);
    expect(total(h), closeTo(118, 1e-6));
  });

  test('H2a venta guardada sin Inc. IGV y reabierta: 1→5→1 vuelve a S/118', () {
    final o = venta(incIgv: false);
    o.setProductsSales(historico(), null);
    final h = reabrir(o, conservarPactos: false);
    expect(total(h), closeTo(118, 1e-6));
    h.setCantidadProductSale(0, 5);
    expect(total(h), closeTo(400, 1e-6));
    h.setCantidadProductSale(0, 1);
    expect(total(h), closeTo(118, 1e-6));
  });

  test('H2b venta guardada sin Inc. IGV y reabierta (tradicional): 2 uds = 2 × S/118 = S/236', () {
    final o = venta(incIgv: false);
    o.setProductsSales(historico(), null);
    final h = reabrir(o, conservarPactos: false);
    h.setCantidadProductSale(0, 2);
    expect(total(h), closeTo(236, 1e-6));
  });

  test('H3 comercial, sin Inc. IGV: tarifa A → B → A vuelve a S/118', () {
    final h = venta(incIgv: false, comercial: true);
    final b = ProductPrice(id: 43, tipoComercialId: 3, tipoPrecio: 'POR_DEFECTO', precio: 90);
    final p = historico(comercial: true, extras: [b]);
    h.setProductsSales(p, null);
    expect(total(h), closeTo(118, 1e-6));
    h.precioComercial(0, b);
    h.precioComercial(0, p.preciosVenta!.first);
    expect(h.snapshot.productsSales.single.productoPrecioId, 41);
    expect(total(h), closeTo(118, 1e-6));
  });

  test('H4 tradicional: alta con Inc. IGV (S/118), vista neta, exonerar conserva S/118: 2 uds = S/236', () {
    final h = venta(incIgv: true);
    h.setProductsSales(historico(), null);
    expect(total(h), closeTo(118, 1e-6));
    h.setIncIgv(false);
    h.setAfectacionIgvProductSale(0, '20');
    expect(total(h), closeTo(118, 1e-6)); // cambiar el tipo de IGV no cambia el cobro
    expect(h.ref.sink.ticket.totalIgv ?? 0, 0);
    h.setCantidadProductSale(0, 2);
    expect(total(h), closeTo(236, 1e-6));
    h.setAfectacionIgvProductSale(0, '10');
    expect(total(h), closeTo(236, 1e-6));
  });

  test('H5 costo de la línea S/40: PEN→USD→PEN vuelve a 40 (TC 4)', () {
    final h = venta();
    h.setProductsSales(historico(), null);
    h.setCurrency('USD');
    expect(h.snapshot.productsSales.single.precioCompraUnitario, closeTo(10, 1e-8));
    h.setCurrency('PEN');
    expect(h.snapshot.productsSales.single.precioCompraUnitario, closeTo(40, 1e-8));
  });
}
