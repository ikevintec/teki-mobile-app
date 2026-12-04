// QA adversarial: documentos recuperados de JSON, tarifas reaplicadas y cambio de afectación.
import 'package:flutter_test/flutter_test.dart';
import 'package:teki_app/src/data/models/teki_model/product_price.dart';
import 'package:teki_app/src/providers/sale/sale_provider.dart';
import 'qa_soporte.dart';

void main() {
  silenciarLogs();
  void alternar(SaleHarness h) => h.setIncIgv(!h.snapshot.incIgv);

  for (final comercial in [false, true]) {
    for (final recargo in [0.0, 10.0]) {
      for (final altaNeta in [true, false]) {
        final caso = 'comercial=$comercial recargo=$recargo altaNeta=$altaNeta';
        Esperado min(double q) => minorista(q, recargo, altaNeta: altaNeta);
        Esperado may(double q) => mayoreo(q, recargo);
        SaleHarness nueva({String moneda = 'PEN'}) {
          final h = venta(incIgv: !altaNeta, comercial: comercial, recargo: recargo, moneda: moneda);
          h.setProductsSales(historico(comercial: comercial, recargo: recargo), null);
          return h;
        }

        // ── Venta guardada y reabierta para editar (línea automática) ──────────
        test('venta reabierta: abrir no cambia el cobro. $caso', () {
          final r = reabrir(nueva(), conservarPactos: false, comercial: comercial, recargo: recargo);
          esperar(r, min(1), paso: 'reabierta');
          final usd = reabrir(nueva(moneda: 'USD'), conservarPactos: false, comercial: comercial, recargo: recargo);
          esperar(usd, min(1) / 4, paso: 'reabierta en USD');
          usd.setCurrency('PEN');
          esperar(usd, min(1), paso: 'reabierta en USD y pasada a PEN');
        });

        test('venta reabierta: 2 uds del mismo tramo conservan el unitario. $caso', () {
          final r = reabrir(nueva(), conservarPactos: false, comercial: comercial, recargo: recargo);
          r.setCantidadProductSale(0, 2);
          esperar(r, min(2), paso: '2 uds');
        }, skip: altaNeta ? 'Pendiente de decisión (preexistente en d802ed6a): ver output/qa-pase-claude-2026-12-04/INFORME.md' : null);

        test('venta reabierta: 1→5→1 recupera el cobro guardado. $caso', () {
          final r = reabrir(nueva(), conservarPactos: false, comercial: comercial, recargo: recargo);
          r.setCantidadProductSale(0, 5);
          esperar(r, may(5), paso: '5 uds');
          r.setCantidadProductSale(0, 1);
          esperar(r, min(1), paso: 'vuelta a 1 ud');
        }, skip: altaNeta ? 'Pendiente de decisión (preexistente en d802ed6a): ver output/qa-pase-claude-2026-12-04/INFORME.md' : null);

        test('venta reabierta en mayoreo (5 uds): bajar a 1 da el minorista del alta. $caso', () {
          final o = nueva();
          o.setCantidadProductSale(0, 5);
          final r = reabrir(o, conservarPactos: false, comercial: comercial, recargo: recargo);
          esperar(r, may(5), paso: 'reabierta');
          r.setCantidadProductSale(0, 6);
          esperar(r, may(6), paso: '6 uds');
          r.setCantidadProductSale(0, 1);
          esperar(r, min(1), paso: '1 ud');
        }, skip: altaNeta ? 'Pendiente de decisión (preexistente en d802ed6a): ver output/qa-pase-claude-2026-12-04/INFORME.md' : null);

        test('venta reabierta: agregar otra unidad del mismo SKU conserva el unitario. $caso', () {
          final r = reabrir(nueva(), conservarPactos: false, comercial: comercial, recargo: recargo);
          r.setProductsSales(historico(comercial: comercial, recargo: recargo), null);
          final t = r.ref.sink.ticket.totalVenta!;
          // Una sola línea con 2 uds o dos líneas de 1 ud: el cobro es el de 2 uds minoristas.
          expect(t, closeTo(min(2).total, 1e-6));
        }, skip: altaNeta ? 'Pendiente de decisión (preexistente en d802ed6a): ver output/qa-pase-claude-2026-12-04/INFORME.md' : null);

        // ── Cotización convertida a venta / pedido existente: precio pactado ──
        for (final modo in [SaleMode.createVenta, SaleMode.editCotizacion, SaleMode.editPedido]) {
          test('documento pactado ($modo): cantidad, moneda y vista conservan el unitario. $caso', () {
            final r = reabrir(nueva(), conservarPactos: true, comercial: comercial, recargo: recargo,
                modo: modo, conIdDeDetalle: true);
            esperar(r, min(1), paso: 'abierto');
            r.setCantidadProductSale(0, 5);
            esperar(r, min(5), paso: '5 uds pactadas');
            alternar(r);
            r.setCurrency('USD');
            esperar(r, min(5) / 4, paso: 'USD');
            r.setCantidadProductSale(0, 1);
            r.setCurrency('PEN');
            alternar(r);
            esperar(r, min(1), paso: 'final');
          });
        }

        test('línea manual reabierta conserva su importe en cualquier operación. $caso', () {
          final o = nueva();
          o.setPrecioProductSale(0, 100);
          final abierto = o.ref.sink.ticket.totalVenta!;
          final r = reabrir(o, conservarPactos: false, comercial: comercial, recargo: recargo);
          expect(r.ref.sink.ticket.totalVenta, closeTo(abierto, 1e-6));
          r.setCantidadProductSale(0, 5);
          r.setCurrency('USD');
          alternar(r);
          r.setCurrency('PEN');
          alternar(r);
          expect(r.ref.sink.ticket.totalVenta, closeTo(abierto * 5, 1e-6));
          r.setCantidadProductSale(0, 1);
          expect(r.ref.sink.ticket.totalVenta, closeTo(abierto, 1e-6));
        });

        // ── Tarifas ───────────────────────────────────────────────────────────
        if (comercial) {
          final otra = ProductPrice(id: 43, tipoComercialId: 3, tipoPrecio: 'POR_DEFECTO', precio: recargo == 0 ? 118 : 128);
          test('tarifa A → otra tarifa B → A: vuelve al cobro del alta con A. $caso', () {
            final h = venta(incIgv: !altaNeta, comercial: true, recargo: recargo);
            final p = historico(comercial: true, recargo: recargo, extras: [otra]);
            h.setProductsSales(p, null);
            esperar(h, min(1), paso: 'alta con A');
            h.precioComercial(0, otra);
            expect(h.snapshot.productsSales.single.productoPrecioId, 43);
            h.precioComercial(0, p.preciosVenta!.first);
            expect(h.snapshot.productsSales.single.productoPrecioId, 41);
            esperar(h, min(1), paso: 'A otra vez');
          }, skip: altaNeta ? 'Pendiente de decisión (preexistente en d802ed6a): ver output/qa-pase-claude-2026-12-04/INFORME.md' : null);

          test('dos tarifas distintas con igual importe de catálogo cobran lo mismo. $caso', () {
            final h = venta(incIgv: !altaNeta, comercial: true, recargo: recargo);
            final p = historico(comercial: true, recargo: recargo, extras: [otra]);
            h.setProductsSales(p, null);
            h.precioComercial(0, otra);
            expect(h.snapshot.productsSales.single.productoPrecioId, 43);
            esperar(h, min(1), paso: 'B, mismo importe de catálogo que A');
          }, skip: altaNeta ? 'Pendiente de decisión (preexistente en d802ed6a): ver output/qa-pase-claude-2026-12-04/INFORME.md' : null);

          test('reaplicar la misma tarifa tras moneda y vista conserva el cobro. $caso', () {
            final h = nueva();
            final a = h.snapshot.productsSales.single.producto!.preciosVenta!.first;
            h.setCurrency('USD');
            alternar(h);
            h.precioComercial(0, a);
            esperar(h, min(1) / 4, paso: 'reaplicada en USD');
            h.setCurrency('PEN');
            alternar(h);
            h.precioComercial(0, a);
            h.precioComercial(0, a);
            esperar(h, min(1), paso: 'reaplicada dos veces en PEN');
          });

          test('reaplicar la tarifa minorista al volver de mayoreo conserva el cobro del alta. $caso', () {
            final h = nueva();
            final a = h.snapshot.productsSales.single.producto!.preciosVenta!.first;
            h.setCantidadProductSale(0, 5);
            h.setCantidadProductSale(0, 1);
            h.precioComercial(0, a);
            esperar(h, min(1), paso: 'reaplicada');
          });
        } else {
          test('elegir en el selector la misma tarifa tradicional del alta conserva el cobro. $caso', () {
            final h = nueva();
            h.applySpecificPrice(0, recargo == 0 ? 118 : 128);
            esperar(h, min(1), paso: 'misma tarifa');
            h.applySpecificPrice(0, recargo == 0 ? 118 : 128);
            esperar(h, min(1), paso: 'misma tarifa otra vez');
          });
        }

        test('mayoreo desactivado o eliminado no se aplica; minorista desactivado no se elige. $caso', () {
          final h = venta(incIgv: !altaNeta, comercial: comercial, recargo: recargo);
          final tipoMin = comercial ? 1 : null, tipoMay = comercial ? 2 : null;
          final base = historico(comercial: comercial, recargo: recargo);
          final p = base.copyWith(preciosVenta: [
            ProductPrice(id: 40, tipoComercialId: tipoMin, tipoPrecio: 'POR_DEFECTO', precio: 999, estado: false),
            base.preciosVenta!.first,
            ProductPrice(id: 45, tipoComercialId: tipoMay, tipoPrecio: 'MAYOREO', unidadesMayoreo: 3, precio: 1, estado: false),
            ProductPrice(id: 46, tipoComercialId: tipoMay, tipoPrecio: 'MAYOREO', unidadesMayoreo: 3, precio: 2, eliminado: true),
            ProductPrice(id: 47, tipoComercialId: tipoMay, tipoPrecio: 'MAYOREO', unidadesMayoreo: 0, precio: 3),
            base.preciosVenta![1],
          ]);
          h.setProductsSales(p, null);
          esperar(h, min(1), paso: 'alta');
          h.setCantidadProductSale(0, 4);
          esperar(h, min(4), paso: '4 uds: los tramos inválidos no aplican');
          h.setCantidadProductSale(0, 5);
          esperar(h, may(5), paso: '5 uds');
          h.setCantidadProductSale(0, 1);
          esperar(h, min(1), paso: 'vuelta');
        });

        // ── Afectación en medio del recorrido ────────────────────────────────
        test('exonerar y volver a gravar en la vista del alta recupera el cobro. $caso', () {
          final h = nueva();
          h.setAfectacionIgvProductSale(0, '20');
          expect(h.ref.sink.ticket.totalIgv ?? 0, 0);
          h.setCantidadProductSale(0, 5);
          h.setCantidadProductSale(0, 1);
          h.setAfectacionIgvProductSale(0, '10');
          esperar(h, min(1), paso: 'gravado otra vez');
        });

        for (final exonerarEnVistaAlterna in [false, true]) {
          test('exonerar (vista alterna=$exonerarEnVistaAlterna) y luego 2 uds = 2 uds y luego exonerar. $caso', () {
            // Mismo estado final (exonerado, 2 uds, vista en que se exoneró) por dos órdenes.
            final a = nueva();
            if (exonerarEnVistaAlterna) alternar(a);
            a.setAfectacionIgvProductSale(0, '20');
            final unaUnidad = a.ref.sink.ticket.totalVenta!;
            a.setCantidadProductSale(0, 2);

            final b = nueva();
            b.setCantidadProductSale(0, 2);
            if (exonerarEnVistaAlterna) alternar(b);
            b.setAfectacionIgvProductSale(0, '20');

            expect(a.ref.sink.ticket.totalIgv ?? 0, 0);
            expect(b.ref.sink.ticket.totalIgv ?? 0, 0);
            expect(a.ref.sink.ticket.totalVenta, closeTo(unaUnidad * 2, 1e-6),
                reason: 'cambiar cantidad dentro del tramo conserva el unitario exonerado');
            expect(a.ref.sink.ticket.totalVenta, closeTo(b.ref.sink.ticket.totalVenta!, 1e-6),
                reason: 'el orden de las operaciones no cambia el cobro');
          }, skip: !comercial ? 'Pendiente de decisión (preexistente en d802ed6a): ver output/qa-pase-claude-2026-12-04/INFORME.md' : null);
        }
      }
    }
  }
}
