// QA adversarial: el cobro depende del ESTADO FINAL, no del recorrido.
// Caso histórico: gravado igv=true, tarifa S/118 (S/128 con recargo 10 %), mayoreo 5 uds a S/80.
import 'package:flutter_test/flutter_test.dart';
import 'qa_soporte.dart';

void main() {
  silenciarLogs();

  for (final comercial in [false, true]) {
    for (final recargo in [0.0, 10.0]) {
      for (final altaNeta in [true, false]) {
        final caso = 'comercial=$comercial recargo=$recargo altaNeta=$altaNeta';
        Esperado min(double q) => minorista(q, recargo, altaNeta: altaNeta);
        Esperado may(double q, [double tarifa = 80]) => mayoreo(q, recargo, tarifa: tarifa);
        void alternar(SaleHarness h) => h.setIncIgv(!h.snapshot.incIgv);

        // Recorridos que terminan en el mismo estado: 1 ud, PEN, vista del alta.
        final recorridos = <String, void Function(SaleHarness h)>{
          'sin operaciones': (h) {},
          '1-5-1-5-1': (h) {
            for (var ciclo = 0; ciclo < 2; ciclo++) {
              h.setCantidadProductSale(0, 5);
              esperar(h, may(5), paso: 'ciclo $ciclo, 5 uds');
              h.setCantidadProductSale(0, 1);
              esperar(h, min(1), paso: 'ciclo $ciclo, 1 ud');
            }
          },
          '1-4-5-6-4-1 (dos lados y umbral exacto)': (h) {
            h.setCantidadProductSale(0, 4);
            esperar(h, min(4), paso: '4 uds');
            h.setCantidadProductSale(0, 5);
            esperar(h, may(5), paso: '5 uds');
            h.setCantidadProductSale(0, 6);
            esperar(h, may(6), paso: '6 uds');
            h.setCantidadProductSale(0, 4);
            esperar(h, min(4), paso: 'vuelta a 4 uds');
            h.setCantidadProductSale(0, 1);
          },
          'decimales 1.5, 4.999, 5.0, 5.5, 1': (h) {
            h.setCantidadProductSale(0, 1.5);
            esperar(h, min(1.5), paso: '1.5');
            h.setCantidadProductSale(0, 4.999);
            esperar(h, min(4.999), paso: '4.999');
            h.setCantidadProductSale(0, 5.0);
            esperar(h, may(5), paso: '5.0');
            h.setCantidadProductSale(0, 5.5);
            esperar(h, may(5.5), paso: '5.5');
            h.setCantidadProductSale(0, 1);
          },
          'alternar IGV, 5, alternar, 1': (h) {
            alternar(h);
            esperar(h, min(1), paso: 'alternar con 1 ud');
            h.setCantidadProductSale(0, 5);
            esperar(h, may(5), paso: '5 uds vista alterna');
            alternar(h);
            esperar(h, may(5), paso: '5 uds vista original');
            h.setCantidadProductSale(0, 1);
          },
          '5, alternar IGV, 1, alternar': (h) {
            h.setCantidadProductSale(0, 5);
            alternar(h);
            h.setCantidadProductSale(0, 1);
            esperar(h, min(1), paso: '1 ud vista alterna');
            alternar(h);
          },
          'alternar IGV ANTES de subir y regresar DESPUÉS de bajar': (h) {
            alternar(h);
            h.setCantidadProductSale(0, 5);
            h.setCantidadProductSale(0, 1);
            esperar(h, min(1), paso: '1 ud vista alterna');
            h.setCantidadProductSale(0, 2);
            esperar(h, min(2), paso: '2 uds vista alterna');
            alternar(h);
            h.setCantidadProductSale(0, 1);
          },
          'USD, 5, PEN, 1': (h) {
            h.setCurrency('USD');
            esperar(h, min(1) / 4, paso: 'USD 1 ud');
            h.setCantidadProductSale(0, 5);
            esperar(h, may(5) / 4, paso: 'USD 5 uds');
            h.setCurrency('PEN');
            esperar(h, may(5), paso: 'PEN 5 uds');
            h.setCantidadProductSale(0, 1);
          },
          '5, USD, 1, 2, PEN, 1': (h) {
            h.setCantidadProductSale(0, 5);
            h.setCurrency('USD');
            h.setCantidadProductSale(0, 1);
            esperar(h, min(1) / 4, paso: 'USD 1 ud');
            h.setCantidadProductSale(0, 2);
            esperar(h, min(2) / 4, paso: 'USD 2 uds');
            h.setCurrency('PEN');
            esperar(h, min(2), paso: 'PEN 2 uds');
            h.setCantidadProductSale(0, 1);
          },
          'USD, alternar, 5, 1, alternar, PEN': (h) {
            h.setCurrency('USD');
            alternar(h);
            h.setCantidadProductSale(0, 5);
            esperar(h, may(5) / 4, paso: 'USD 5 uds');
            h.setCantidadProductSale(0, 1);
            esperar(h, min(1) / 4, paso: 'USD 1 ud');
            alternar(h);
            h.setCurrency('PEN');
          },
          'PEN-USD-PEN tres veces con alternancias': (h) {
            for (var i = 0; i < 3; i++) {
              h.setCurrency('USD');
              alternar(h);
              h.setCurrency('PEN');
              alternar(h);
            }
          },
          'agregar B, mayoreo de B, mayoreo de A, quitar B, 1': (h) {
            h.setProductsSales(otroSku(comercial: comercial), null);
            h.setCantidadProductSale(1, 5);
            h.setCantidadProductSale(0, 5);
            h.setCantidadProductSale(1, 1);
            quitar(h, 1);
            esperar(h, may(5), paso: 'A en mayoreo sin B');
            h.setCantidadProductSale(0, 1);
          },
          're-agregar el mismo SKU (2 uds) y volver a 1': (h) {
            h.setProductsSales(historico(comercial: comercial, recargo: recargo, segundoTramo: true), null);
            expect(h.snapshot.productsSales, hasLength(1));
            esperar(h, min(2), paso: 'mismo SKU dos veces');
            h.setCantidadProductSale(0, 1);
          },
          're-agregar el mismo SKU cinco veces y volver a 1': (h) {
            for (var i = 0; i < 4; i++) {
              h.setProductsSales(historico(comercial: comercial, recargo: recargo, segundoTramo: true), null);
            }
            expect(h.snapshot.productsSales, hasLength(1));
            esperar(h, may(5), paso: 'cinco altas del mismo SKU');
            h.setCantidadProductSale(0, 1);
          },
          'formulario: 5, 2, 1': (h) {
            formulario(h, 0, 5);
            esperar(h, may(5), paso: 'formulario 5');
            formulario(h, 0, 2);
            esperar(h, min(2), paso: 'formulario 2');
            formulario(h, 0, 1);
          },
          'dos tramos: 10, 12, 7, 10, 3, 1': (h) {
            h.setCantidadProductSale(0, 10);
            esperar(h, may(10, 60), paso: '10 uds segundo tramo');
            h.setCantidadProductSale(0, 12);
            esperar(h, may(12, 60), paso: '12 uds segundo tramo');
            h.setCantidadProductSale(0, 7);
            esperar(h, may(7), paso: '7 uds primer tramo');
            h.setCantidadProductSale(0, 10);
            esperar(h, may(10, 60), paso: '10 uds otra vez');
            h.setCantidadProductSale(0, 3);
            esperar(h, min(3), paso: '3 uds minorista');
            h.setCantidadProductSale(0, 1);
          },
          'dos tramos en USD con alternancia: 9.999, 10, 4.999, 1': (h) {
            h.setCurrency('USD');
            h.setCantidadProductSale(0, 9.999);
            esperar(h, may(9.999) / 4, paso: '9.999');
            alternar(h);
            h.setCantidadProductSale(0, 10);
            esperar(h, may(10, 60) / 4, paso: '10');
            h.setCantidadProductSale(0, 4.999);
            esperar(h, min(4.999) / 4, paso: '4.999');
            alternar(h);
            h.setCurrency('PEN');
            h.setCantidadProductSale(0, 1);
          },
        };

        recorridos.forEach((nombre, recorrer) {
          test('recorrido «$nombre» termina igual que el alta. $caso', () {
            final h = venta(incIgv: !altaNeta, comercial: comercial, recargo: recargo);
            h.setProductsSales(historico(comercial: comercial, recargo: recargo, segundoTramo: true), null);
            esperar(h, min(1), paso: 'alta');
            final alta = foto(h.snapshot.productsSales.single);
            recorrer(h);
            expect(h.snapshot.productsSales, hasLength(1));
            esperar(h, min(1), paso: 'estado final');
            expect(foto(h.snapshot.productsSales.single), alta);
            expect(h.snapshot.incIgv, !altaNeta);
            expect(h.snapshot.currency!.codigoMoneda, 'PEN');
          });
        });

        test('quitar la línea y volver a agregarla da el cobro del alta. $caso', () {
          final h = venta(incIgv: !altaNeta, comercial: comercial, recargo: recargo);
          final p = historico(comercial: comercial, recargo: recargo);
          h.setProductsSales(p, null);
          h.setCantidadProductSale(0, 5);
          h.setCurrency('USD');
          quitar(h, 0);
          expect(h.ref.sink.ticket.totalVenta, 0);
          h.setCurrency('PEN');
          h.setProductsSales(p, null);
          esperar(h, min(1), paso: 'alta nueva');
        });

        // Estado final distinto del alta: todas las órdenes de las mismas operaciones coinciden.
        // B (S/50) se cobra según la vista vigente AL AGREGARLO (regla del alta):
        // vista neta: 50 es base (+18 % = 59); vista con IGV: 50 es el cobro.
        // Con recargo 10 % la tarifa 50 lleva el recargo dentro: base = 50/1,28.
        Esperado esperadoB(bool vistaNeta) => recargo == 0
            ? (vistaNeta ? const Esperado(59, 9, 0) : const Esperado(50, 50 * 18 / 118, 0))
            : (vistaNeta
                ? const Esperado(59, 50 / 1.28 * 1.18 * .18, 50 / 1.28 * 1.18 * .10)
                : const Esperado(50, 50 / 1.28 * .18, 50 / 1.28 * .10));
        bool? vistaNetaAlAgregarB;
        final ops = [
          Paso('6 uds', (h) => h.setCantidadProductSale(0, 6)),
          Paso('USD', (h) => h.setCurrency('USD')),
          Paso('alternar IGV', alternar),
          Paso('agregar B', (h) {
            vistaNetaAlAgregarB = !h.snapshot.incIgv;
            h.setProductsSales(otroSku(comercial: comercial), null);
          }),
        ];
        for (final orden in permutaciones(ops)) {
          test('orden ${orden.join(' → ')}: 6 uds de mayoreo + B en USD. $caso', () {
            final h = venta(incIgv: !altaNeta, comercial: comercial, recargo: recargo);
            h.setProductsSales(historico(comercial: comercial, recargo: recargo), null);
            for (final paso in orden) {
              paso.run(h);
            }
            esperar(h, (may(6) + esperadoB(vistaNetaAlAgregarB!)) / 4, paso: 'final');
            if (comercial) expect(h.snapshot.productsSales.first.productoPrecioId, 42);
          });
        }
        final opsTramo = [
          Paso('2 uds', (h) => h.setCantidadProductSale(0, 2)),
          Paso('USD', (h) => h.setCurrency('USD')),
          Paso('alternar IGV', alternar),
        ];
        for (final orden in permutaciones(opsTramo)) {
          test('orden ${orden.join(' → ')}: 2 uds minoristas en USD. $caso', () {
            final h = venta(incIgv: !altaNeta, comercial: comercial, recargo: recargo);
            h.setProductsSales(historico(comercial: comercial, recargo: recargo), null);
            for (final paso in orden) {
              paso.run(h);
            }
            esperar(h, min(2) / 4, paso: 'final');
            if (comercial) expect(h.snapshot.productsSales.first.productoPrecioId, 41);
          });
        }
      }
    }
  }
}
