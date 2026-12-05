// QA adversarial: precio manual en distintos órdenes, aislamiento entre líneas y costo de la línea.
import 'package:flutter_test/flutter_test.dart';
import 'qa_soporte.dart';

void main() {
  silenciarLogs();
  void alternar(SaleHarness h) => h.setIncIgv(!h.snapshot.incIgv);

  for (final comercial in [false, true]) {
    for (final vistaNeta in [false, true]) {
      for (final afectacion in ['10', '20']) {
        final caso = 'comercial=$comercial vistaNeta=$vistaNeta afectación=$afectacion';
        // Precio manual 100 tecleado por un usuario autorizado.
        // Vista con IGV: 100 es el cobro (gravado: IGV = 100·18/118). Vista neta
        // gravada: 100 es base, cobro 118, IGV 18. Exonerado: 100 sin IGV.
        Esperado manual(double q) => afectacion != '10'
            ? Esperado(100 * q, 0, 0)
            : vistaNeta
                ? Esperado(118 * q, 18 * q, 0)
                : Esperado(100 * q, 100 * q * 18 / 118, 0);

        final ops = [
          Paso('6 uds (cruza mayoreo)', (h) => h.setCantidadProductSale(0, 6)),
          Paso('USD→PEN', (h) {
            h.setCurrency('USD');
            h.setCurrency('PEN');
          }),
          Paso('alternar dos veces', (h) {
            alternar(h);
            alternar(h);
          }),
          Paso('agregar y quitar B', (h) {
            h.setProductsSales(otroSku(comercial: comercial), null);
            h.setCantidadProductSale(1, 5);
            quitar(h, 1);
          }),
          Paso('formulario 4 uds', (h) => formulario(h, 0, 4)),
        ];
        for (final orden in permutaciones(ops)) {
          test('manual 100 se conserva: ${orden.join(' → ')} → 3 uds. $caso', () {
            final h = venta(incIgv: !vistaNeta, comercial: comercial);
            h.setProductsSales(historico(comercial: comercial, afectacion: afectacion), null);
            h.setPrecioProductSale(0, 100);
            esperar(h, manual(1), paso: 'manual');
            for (final paso in orden) {
              paso.run(h);
            }
            h.setCantidadProductSale(0, 3);
            esperar(h, manual(3), paso: 'final');
            final l = h.snapshot.productsSales.single;
            expect(l.precioManual, isTrue);
            expect(l.origenPrecio, 'MANUAL');
            expect(l.codigoTipoAfectacionIgv, afectacion);
          });
        }

        // Estado final en otra moneda y otra vista: cualquier orden coincide.
        final opsFinales = [
          Paso('6 uds', (h) => h.setCantidadProductSale(0, 6)),
          Paso('USD', (h) => h.setCurrency('USD')),
          Paso('alternar IGV', alternar),
        ];
        for (final orden in permutaciones(opsFinales)) {
          test('manual 100: ${orden.join(' → ')} da 6 uds en USD. $caso', () {
            final h = venta(incIgv: !vistaNeta, comercial: comercial);
            h.setProductsSales(historico(comercial: comercial, afectacion: afectacion), null);
            h.setPrecioProductSale(0, 100);
            for (final paso in orden) {
              paso.run(h);
            }
            esperar(h, manual(6) / 4, paso: 'final');
            expect(h.snapshot.productsSales.single.origenPrecio, 'MANUAL');
          });
        }
      }

      test('manual tecleado en USD vuelve a su importe tras PEN y mayoreo. comercial=$comercial vistaNeta=$vistaNeta', () {
        final h = venta(incIgv: !vistaNeta, comercial: comercial, moneda: 'USD');
        h.setProductsSales(historico(comercial: comercial), null);
        h.setPrecioProductSale(0, 25);
        // 25 USD: vista con IGV cobra 25; vista neta cobra 29,50 (IGV 4,50).
        final usd = vistaNeta ? const Esperado(29.5, 4.5, 0) : const Esperado(25, 25 * 18 / 118, 0);
        esperar(h, usd, paso: 'manual USD');
        h.setCurrency('PEN');
        esperar(h, Esperado(usd.total * 4, usd.igv * 4, 0), paso: 'PEN');
        h.setCantidadProductSale(0, 5);
        alternar(h);
        h.setCurrency('USD');
        esperar(h, Esperado(usd.total * 5, usd.igv * 5, 0), paso: 'USD 5 uds');
        alternar(h);
        h.setCantidadProductSale(0, 1);
        esperar(h, usd, paso: 'final');
      });

      for (final recargo in [0.0, 10.0]) {
        final caso = 'comercial=$comercial vistaNeta=$vistaNeta recargo=$recargo';

        test('editar B no altera el importe de A manual ni de A automática. $caso', () {
          final h = venta(incIgv: !vistaNeta, comercial: comercial, recargo: recargo);
          h.setProductsSales(historico(comercial: comercial, recargo: recargo), null);
          h.setProductsSales(historico(comercial: comercial, recargo: recargo, id: 11), null);
          h.setPrecioProductSale(1, 100);
          final a0 = foto(h.snapshot.productsSales[0]);
          final a1 = foto(h.snapshot.productsSales[1]);
          void intactas(String paso) {
            expect(foto(h.snapshot.productsSales[0]), a0, reason: 'A automática tras $paso');
            expect(foto(h.snapshot.productsSales[1]), a1, reason: 'A manual tras $paso');
          }

          h.setProductsSales(otroSku(comercial: comercial), null);
          intactas('agregar B');
          h.setCantidadProductSale(2, 5);
          intactas('B a mayoreo');
          h.setPrecioProductSale(2, 33);
          intactas('precio manual en B');
          h.setCantidadProductSale(2, 1);
          intactas('B a 1');
          formulario(h, 2, 7);
          intactas('formulario de B');
          h.setAfectacionIgvProductSale(2, '20');
          intactas('B exonerado');
          h.setProductsSales(otroSku(comercial: comercial, id: 78), null);
          intactas('agregar C');
          quitar(h, 3);
          quitar(h, 2);
          intactas('quitar B y C');
          h.setCurrency('USD');
          h.setCurrency('PEN');
          intactas('USD y vuelta');
          alternar(h);
          alternar(h);
          intactas('alternar dos veces');
        });

        test('recargo único tras N operaciones en línea automática. $caso', () {
          final h = venta(incIgv: !vistaNeta, comercial: comercial, recargo: recargo);
          final p = historico(comercial: comercial, recargo: recargo);
          h.setProductsSales(p, null);
          for (var i = 0; i < 4; i++) {
            h.setCantidadProductSale(0, 2);
            h.setProductsSales(p, null); // 3 uds
            formulario(h, 0, 2);
            h.setCurrency('USD');
            alternar(h);
            h.setCurrency('PEN');
            alternar(h);
            esperar(h, minorista(2, recargo, altaNeta: vistaNeta), paso: 'vuelta $i');
          }
          if (comercial) {
            // Reaplicar la misma tarifa (queda como elegida en Acciones) no suma otro recargo.
            for (var i = 0; i < 3; i++) {
              h.precioComercial(0, p.preciosVenta!.first);
              h.setCurrency('USD');
              h.setCurrency('PEN');
            }
            esperar(h, minorista(2, recargo, altaNeta: vistaNeta), paso: 'tarifa reaplicada');
          }
          // Proporción recargo/base constante: 10 % de la base o cero.
          final t = h.ref.sink.ticket;
          expect((t.otrosCargos ?? 0) / t.totalValorVenta!, closeTo(recargo / 100, 1e-9));
        });
      }
    }
  }

  // Costo unitario de la línea (S/40): se convierte a la moneda del documento y debe volver.
  for (final manual in [false, true]) {
    for (final ciclos in [1, 3]) {
      test('el costo de la línea vuelve a S/40 tras $ciclos ciclo(s) PEN→USD→PEN. manual=$manual', () {
        final h = venta();
        h.setProductsSales(historico(), null);
        if (manual) h.setPrecioProductSale(0, 100);
        expect(h.snapshot.productsSales.single.precioCompraUnitario, closeTo(40, 1e-8));
        for (var i = 0; i < ciclos; i++) {
          h.setCurrency('USD');
          expect(h.snapshot.productsSales.single.precioCompraUnitario, closeTo(10, 1e-8), reason: 'USD ciclo $i');
          h.setCurrency('PEN');
          expect(h.snapshot.productsSales.single.precioCompraUnitario, closeTo(40, 1e-8), reason: 'PEN ciclo $i');
        }
      });
    }
  }

  test('el costo en USD no cambia al elegir de nuevo USD', () {
    final h = venta();
    h.setProductsSales(historico(), null);
    h.setCurrency('USD');
    h.setCurrency('USD');
    expect(h.snapshot.productsSales.single.precioCompraUnitario, closeTo(10, 1e-8));
    esperar(h, const Esperado(29.5, 4.5, 0));
  });
}
