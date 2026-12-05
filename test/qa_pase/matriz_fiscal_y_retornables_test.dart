// QA adversarial: matriz igv × afectación × vista del alta con ciclos de cantidad,
// moneda y vista; y envases retornables (canje, venta con envase, préstamo).
import 'package:flutter_test/flutter_test.dart';
import 'package:teki_app/src/data/models/teki_model/product.dart';
import 'package:teki_app/src/data/models/teki_model/product_price.dart';
import 'package:teki_app/src/providers/sale/products/helpers/ticket_detail_helper.dart';
import 'qa_soporte.dart';

void main() {
  silenciarLogs();
  void alternar(SaleHarness h) => h.setIncIgv(!h.snapshot.incIgv);

  for (final comercial in [false, true]) {
    for (final flag in [true, false, null]) {
      for (final afectacion in ['10', '20', '30']) {
        for (final altaNeta in [false, true]) {
          final caso = 'comercial=$comercial igv=$flag afectación=$afectacion altaNeta=$altaNeta';
          // Tarifa 15, mayoreo 8 desde 5 uds. Regla vigente del alta (precios_compatibilidad_test):
          //  vista con IGV: igv=true cobra 15; si no, 15·1,18 = 17,70.
          //  vista neta: igual, salvo exonerado/inafecto sin la bandera, que cobra 15 (formato anterior).
          // Mayoreo: la tarifa registrada es el cobro (8 con igv=true; 8·1,18 = 9,44 si no).
          final unitario = flag == true ? 15.0 : (altaNeta && afectacion != '10' ? 15.0 : 17.7);
          final unitarioMayoreo = flag == true ? 8.0 : 9.44;
          Esperado e(double cobro) => Esperado(cobro, afectacion == '10' ? cobro * 18 / 118 : 0, 0);
          Product producto() => Product(id: 10, moneda: 'PEN', igv: flag, tipoAfectacion: afectacion, precioCompra: 4,
            preciosVenta: [
              ProductPrice(id: 41, tipoComercialId: comercial ? 1 : null, tipoPrecio: 'POR_DEFECTO', precio: 15),
              ProductPrice(id: 42, tipoComercialId: comercial ? 2 : null, tipoPrecio: 'MAYOREO', precio: 8, unidadesMayoreo: 5),
            ]);

          test('matriz: ciclos de cantidad, vista y moneda vuelven al alta. $caso', () {
            final h = venta(incIgv: !altaNeta, comercial: comercial);
            h.setProductsSales(producto(), null);
            esperar(h, e(unitario), paso: 'alta');
            h.setCantidadProductSale(0, 5);
            esperar(h, e(unitarioMayoreo * 5), paso: '5 uds');
            h.setCantidadProductSale(0, 1);
            esperar(h, e(unitario), paso: 'vuelta a 1');
            alternar(h);
            esperar(h, e(unitario), paso: 'vista alterna');
            h.setCantidadProductSale(0, 2);
            esperar(h, e(unitario * 2), paso: '2 uds vista alterna');
            h.setCurrency('USD');
            esperar(h, e(unitario * 2) / 4, paso: 'USD');
            h.setCantidadProductSale(0, 5.5);
            esperar(h, e(unitarioMayoreo * 5.5) / 4, paso: 'USD mayoreo 5.5');
            alternar(h);
            h.setCantidadProductSale(0, 4.999);
            esperar(h, e(unitario * 4.999) / 4, paso: 'USD 4.999');
            h.setCurrency('PEN');
            h.setCantidadProductSale(0, 1);
            esperar(h, e(unitario), paso: 'final');
            expect(h.snapshot.productsSales.single.codigoTipoAfectacionIgv, afectacion);
            expect(h.snapshot.productsSales.single.precioManual, isFalse);
          });

          test('matriz: alta directa en USD equivale a alta en PEN y cambio a USD. $caso', () {
            final a = venta(incIgv: !altaNeta, comercial: comercial, moneda: 'USD');
            a.setProductsSales(producto(), null);
            final b = venta(incIgv: !altaNeta, comercial: comercial);
            b.setProductsSales(producto(), null);
            b.setCurrency('USD');
            esperar(a, e(unitario) / 4, paso: 'alta en USD');
            esperar(b, e(unitario) / 4, paso: 'alta en PEN y USD');
            a.setCantidadProductSale(0, 6);
            b.setCantidadProductSale(0, 6);
            esperar(a, e(unitarioMayoreo * 6) / 4, paso: 'a 6 uds');
            esperar(b, e(unitarioMayoreo * 6) / 4, paso: 'b 6 uds');
            a.setCurrency('PEN');
            a.setCantidadProductSale(0, 1);
            esperar(a, e(unitario), paso: 'a vuelve a PEN y 1 ud');
          });
        }
      }
    }
  }

  // ── Envases retornables: tarifa normal 28, canje 12, canje por mayoreo 10 desde 5 uds.
  // Las tarifas de retornables son el cobro final (IGV incluido) en ambas vistas.
  Esperado bruto(double cobro) => Esperado(cobro, cobro * 18 / 118, 0);
  for (final vistaNeta in [false, true]) {
    SaleHarness conEnvase({String moneda = 'PEN'}) {
      final h = venta(incIgv: !vistaNeta, retornables: true, moneda: moneda);
      h.setProductsSales(product, null);
      return h;
    }

    test('canje: cantidad, moneda y vista en ciclo vuelven a 12. vistaNeta=$vistaNeta', () {
      final h = conEnvase();
      expect(modoEnvase(h.snapshot.productsSales.single), ModoEnvase.canje);
      esperar(h, bruto(12), paso: 'alta en canje');
      for (var i = 0; i < 2; i++) {
        h.setCantidadProductSale(0, 5);
        esperar(h, bruto(50), paso: 'canje mayoreo');
        h.setCurrency('USD');
        esperar(h, bruto(12.5), paso: 'USD');
        alternar(h);
        h.setCantidadProductSale(0, 4);
        esperar(h, bruto(12), paso: 'USD 4 uds a 12 = 48/4');
        h.setCantidadProductSale(0, 6);
        esperar(h, bruto(15), paso: 'USD 6 uds a 10 = 60/4');
        h.setCurrency('PEN');
        alternar(h);
        h.setCantidadProductSale(0, 1);
        esperar(h, bruto(12), paso: 'vuelta $i');
      }
    });

    final finales = {
      ModoEnvase.venta: 28.0 * 5, // la venta con envase no usa tarifas de canje ni su mayoreo
      ModoEnvase.prestamo: 10.0 * 5,
      ModoEnvase.canje: 10.0 * 5,
    };
    finales.forEach((modo, cobro) {
      final ops = [
        Paso('modo $modo', (h) {
          h.setModoEnvase(0, ModoEnvase.venta);
          h.setModoEnvase(0, modo);
        }),
        Paso('5 uds', (h) => h.setCantidadProductSale(0, 5)),
        Paso('USD', (h) => h.setCurrency('USD')),
        Paso('alternar IGV', alternar),
      ];
      for (final orden in permutaciones(ops)) {
        test('retornable ${orden.join(' → ')}: mismo cobro final. vistaNeta=$vistaNeta', () {
          final h = conEnvase();
          for (final paso in orden) {
            paso.run(h);
          }
          expect(modoEnvase(h.snapshot.productsSales.single), modo);
          esperar(h, bruto(cobro) / 4, paso: 'final');
        });
      }
    });

    test('retornable manual: se conserva con cantidad, modalidad, moneda y vista; restablecer vuelve a la tarifa. vistaNeta=$vistaNeta', () {
      final h = conEnvase();
      h.setPrecioProductSale(0, 15);
      // 15 tecleado: vista con IGV cobra 15; vista neta cobra 15·1,18 = 17,70.
      final u = vistaNeta ? 17.7 : 15.0;
      esperar(h, bruto(u), paso: 'manual');
      h.setCantidadProductSale(0, 5);
      esperar(h, bruto(u * 5), paso: '5 uds');
      h.setModoEnvase(0, ModoEnvase.venta);
      esperar(h, bruto(u * 5), paso: 'venta con envase');
      h.setCurrency('USD');
      alternar(h);
      esperar(h, bruto(u * 5) / 4, paso: 'USD');
      h.setModoEnvase(0, ModoEnvase.prestamo);
      h.setCurrency('PEN');
      alternar(h);
      esperar(h, bruto(u * 5), paso: 'préstamo en PEN');
      h.restablecerPrecioEnvase(0);
      esperar(h, bruto(50), paso: 'restablecido: préstamo usa canje por mayoreo');
      h.setModoEnvase(0, ModoEnvase.venta);
      esperar(h, bruto(140), paso: 'venta con envase automática');
      h.setCantidadProductSale(0, 1);
      h.setModoEnvase(0, ModoEnvase.canje);
      esperar(h, bruto(12), paso: 'canje 1 ud');
    });

    test('dos líneas del mismo retornable son independientes. vistaNeta=$vistaNeta', () {
      final h = conEnvase();
      h.setProductsSales(product, null);
      expect(h.snapshot.productsSales, hasLength(2));
      h.setModoEnvase(1, ModoEnvase.venta);
      h.setPrecioProductSale(0, 15);
      final manual = foto(h.snapshot.productsSales[0]);
      h.setCantidadProductSale(1, 5);
      h.setModoEnvase(1, ModoEnvase.canje);
      expect(foto(h.snapshot.productsSales[0]), manual);
      final u = vistaNeta ? 17.7 : 15.0;
      esperar(h, bruto(u + 50), paso: 'manual + canje por mayoreo');
      h.setCurrency('USD');
      h.setCurrency('PEN');
      expect(foto(h.snapshot.productsSales[0]), manual);
      esperar(h, bruto(u + 50), paso: 'tras USD y vuelta');
    });

    test('retornable reabierto de una venta guardada conserva el importe. vistaNeta=$vistaNeta', () {
      final o = conEnvase();
      o.setCantidadProductSale(0, 5);
      final r = reabrir(o, conservarPactos: false, retornables: true);
      esperar(r, bruto(50), paso: 'reabierto');
      r.setCurrency('USD');
      r.setCurrency('PEN');
      esperar(r, bruto(50), paso: 'USD y vuelta');
      r.setCantidadProductSale(0, 6);
      // Retornable cargado = precio negociado (paridad web): conserva 10 por unidad.
      esperar(r, bruto(60), paso: '6 uds');
    });
  }
}
