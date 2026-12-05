import 'package:flutter_test/flutter_test.dart';
import 'package:teki_app/src/data/models/response/purchase_response.dart';
import 'package:teki_app/src/data/models/teki_model/batch_product.dart';
import 'package:teki_app/src/data/models/teki_model/currency.dart';
import 'package:teki_app/src/data/models/teki_model/payment_method.dart';
import 'package:teki_app/src/data/models/teki_model/product.dart';
import 'package:teki_app/src/data/models/teki_model/purchase.dart';
import 'package:teki_app/src/data/models/teki_model/supplier.dart';
import 'package:teki_app/src/domain/repositories/purchases_repository.dart';
import 'package:teki_app/src/providers/purchases/purchase_form_provider.dart';

class _Repo implements PurchasesRepository {
  Purchase? guardada;

  @override
  Future<Purchase> savePurchase(Purchase purchase) async => guardada = purchase;

  @override
  Future<PurchaseResponse> getPurchases(Map<String, dynamic> params) => throw UnimplementedError();

  @override
  Future<void> cancelPurchase(int id, String motivo) => throw UnimplementedError();

  @override
  Future<List<Supplier>> searchSuppliers(String query) => throw UnimplementedError();
}

const _igv = 0.18;

Product _producto(int id, String? afectacion, {bool? lotes}) =>
    Product(id: id, nombre: 'P$id', tipoAfectacion: afectacion, precioCompra: 11.8, validacionLote: lotes);

PurchaseFormItem _linea(String? afectacion, double precio, {double cantidad = 2}) =>
    PurchaseFormItem(product: _producto(1, afectacion), cantidad: cantidad, precioCompra: precio);

void main() {
  group('Línea de compra: IGV solo en gravadas', () {
    test('gravada sin IGV suma el IGV al precio final y el neto es el digitado', () {
      final linea = _linea('10', 10);
      expect(linea.precioFinal(false, _igv), closeTo(11.8, 1e-9));
      expect(linea.precioNeto(false, _igv), closeTo(10, 1e-9));
    });

    test('gravada con IGV conserva el precio y el neto descuenta el IGV', () {
      final linea = _linea('10', 11.8);
      expect(linea.precioFinal(true, _igv), 11.8);
      expect(linea.precioNeto(true, _igv), closeTo(10, 1e-9));
    });

    test('afectación vacía o nula se trata como gravada', () {
      expect(_linea(null, 10).gravado, isTrue);
      expect(_linea('', 10).gravado, isTrue);
    });

    test('exonerada o inafecta no suma ni resta IGV, con o sin IGV', () {
      for (final afectacion in ['20', '30']) {
        for (final incIgv in [true, false]) {
          final linea = _linea(afectacion, 10);
          expect(linea.precioFinal(incIgv, _igv), 10, reason: '$afectacion incIgv=$incIgv');
          expect(linea.precioNeto(incIgv, _igv), 10, reason: '$afectacion incIgv=$incIgv');
        }
      }
    });
  });

  group('Totales de la compra', () {
    test('mezcla gravada y exonerada sin IGV: el IGV solo sale de la gravada', () {
      final form = PurchaseFormState(
        fecha: DateTime(2026, 12, 2),
        incIgv: false,
        items: [_linea('10', 10), _linea('20', 10)],
      );
      expect(form.totalCompra(_igv), closeTo(43.6, 1e-9)); // 2×11.80 + 2×10
      expect(form.baseImponible(_igv), closeTo(20, 1e-9));
      expect(form.noGravado(_igv), closeTo(20, 1e-9));
      expect(form.montoIgv(_igv), closeTo(3.6, 1e-9));
    });

    test('solo gravadas con IGV: base + IGV = total, sin exonerado', () {
      final form = PurchaseFormState(fecha: DateTime(2026, 12, 2), items: [_linea('10', 11.8)]);
      expect(form.totalCompra(_igv), closeTo(23.6, 1e-9));
      expect(form.baseImponible(_igv), closeTo(20, 1e-9));
      expect(form.noGravado(_igv), 0);
      expect(form.montoIgv(_igv), closeTo(3.6, 1e-9));
    });
  });

  group('Agregar productos', () {
    test('un producto con lotes se agrega y exige lotes que sumen lo que ingresa', () {
      final notifier = PurchaseFormNotifier(_Repo());
      expect(notifier.addProduct(_producto(7, '10', lotes: true)), isNull);
      notifier
        ..setCantidad(0, 3)
        ..setBonificada(0, 1);
      expect(notifier.state.items.single.cantidadInventario, 4);
      expect(notifier.state.errorItems(_igv), endsWith('deben sumar 4'));
      notifier.setLotes(0, const [LoteCompra(serie: 'A', cantidad: 2.5), LoteCompra(serie: 'B', cantidad: 1.5)]);
      expect(notifier.state.errorItems(_igv), isNull);
    });

    test('un producto sin lotes se agrega una sola vez', () {
      final notifier = PurchaseFormNotifier(_Repo());
      expect(notifier.addProduct(_producto(8, '10', lotes: false)), isNull);
      expect(notifier.addProduct(_producto(8, '10')), contains('ya está agregado'));
      expect(notifier.state.items, hasLength(1));
    });

    Product conNeto(int id, String afectacion) => Product(
        id: id, nombre: 'P$id', tipoAfectacion: afectacion, precioCompra: 11.8, precioCompraNeto: 10);

    test('con «Precios incluyen IGV» precarga el precio de compra con IGV', () {
      final notifier = PurchaseFormNotifier(_Repo());
      notifier.addProduct(conNeto(1, '10'));
      expect(notifier.state.items.single.precioCompra, 11.8);
    });

    test('sin IGV una gravada precarga el neto y no vuelve a sumar el IGV', () {
      final notifier = PurchaseFormNotifier(_Repo())..setIncIgv(false);
      notifier.addProduct(conNeto(1, '10'));
      final linea = notifier.state.items.single;
      expect(linea.precioCompra, closeTo(10, 1e-9));
      expect(linea.precioFinal(false, _igv), closeTo(11.8, 1e-9));
    });

    test('sin IGV el neto sale del precio con IGV aunque el neto guardado falte, sea 0 o use otra tasa', () {
      final notifier = PurchaseFormNotifier(_Repo())..setIncIgv(false);
      notifier.addProduct(Product(id: 1, nombre: 'Sin neto', tipoAfectacion: '10', precioCompra: 11.8), igvRate: _igv);
      notifier.addProduct(
          Product(id: 2, nombre: 'Neto 0', tipoAfectacion: '10', precioCompra: 11.8, precioCompraNeto: 0), igvRate: _igv);
      // Neto guardado con la tasa reducida de un restaurante (10.5 %): la compra usa la suya.
      notifier.addProduct(
          Product(id: 3, nombre: 'Rest', tipoAfectacion: '10', precioCompra: 11.8, precioCompraNeto: 11.8 / 1.105),
          igvRate: _igv);
      for (final linea in notifier.state.items) {
        expect(linea.precioCompra, closeTo(10, 1e-9));
        expect(linea.precioFinal(false, _igv), closeTo(11.8, 1e-9));
      }
    });

    test('un producto con moneda vacía se trata como soles y precarga su precio', () {
      final notifier = PurchaseFormNotifier(_Repo());
      notifier.addProduct(Product(id: 4, nombre: 'Vacía', tipoAfectacion: '10', moneda: '', precioCompra: 11.8));
      expect(notifier.state.items.single.precioCompra, 11.8);
      expect(monedaDeProducto(Product(moneda: '')), 'PEN');
      expect(monedaDeProducto(Product(moneda: 'USD')), 'USD');
    });

    test('sin IGV una exonerada precarga su precio de compra', () {
      final notifier = PurchaseFormNotifier(_Repo())..setIncIgv(false);
      notifier.addProduct(Product(id: 2, nombre: 'E', tipoAfectacion: '20', precioCompra: 10, precioCompraNeto: 10));
      expect(notifier.state.items.single.precioCompra, 10);
    });
  });

  test('el payload envía el neto sin IGV solo en la gravada y el total cuadra con las líneas', () async {
    final repo = _Repo();
    final notifier = PurchaseFormNotifier(repo);
    notifier.addProduct(_producto(1, '10'));
    notifier.addProduct(_producto(2, '20'));
    notifier.setIncIgv(false);
    notifier.setPrecio(0, 10);
    notifier.setPrecio(1, 10);
    notifier.setMetodoPago(PaymentMethod(id: 1));

    await notifier.submit(idPuntoVenta: 1, idEstacionVenta: 1, codigoMoneda: 'PEN', igvRate: _igv);

    final items = repo.guardada!.items!;
    expect(items[0].precioCompra, closeTo(11.8, 1e-9));
    expect(items[0].precioCompraNeto, closeTo(10, 1e-9));
    expect(items[0].producto!.precioCompraNeto, closeTo(10, 1e-9));
    expect(items[1].precioCompra, 10);
    expect(items[1].precioCompraNeto, 10);
    expect(items[1].producto!.precioCompraNeto, 10);
    expect(repo.guardada!.movimientoCaja!.pagos!.first.monto, closeTo(21.8, 1e-9));
  });

  test('un producto en dólares guarda su costo convertido; la línea sigue en soles', () async {
    final repo = _Repo();
    final notifier = PurchaseFormNotifier(repo);
    notifier.addProduct(Product(id: 3, nombre: 'USD', tipoAfectacion: '10', moneda: 'USD', precioCompra: 1));
    // El costo de 1 dólar no se precarga como si fueran soles.
    expect(notifier.state.items.single.precioCompra, 0);
    notifier.setPrecio(0, 37.5);
    notifier.setMetodoPago(PaymentMethod(id: 1));

    await notifier.submit(
      idPuntoVenta: 1,
      idEstacionVenta: 1,
      codigoMoneda: 'PEN',
      igvRate: _igv,
      monedas: [Currency(codigoMoneda: 'PEN', tipoCambio: 1), Currency(codigoMoneda: 'USD', tipoCambio: 3.75)],
    );

    final item = repo.guardada!.items!.single;
    expect(item.precioCompra, 37.5);
    expect(item.producto!.moneda, 'USD');
    expect(item.producto!.precioCompra, closeTo(10, 1e-9));
    expect(item.producto!.monedaReferencial, 'PEN');
    expect(item.producto!.precioCompraReferencial, 37.5);
  });

  test('sin tipo de cambio de la moneda del producto no se registra la compra', () async {
    final repo = _Repo();
    final notifier = PurchaseFormNotifier(repo);
    notifier.addProduct(Product(id: 3, nombre: 'USD', tipoAfectacion: '10', moneda: 'USD', precioCompra: 1));
    notifier.setPrecio(0, 37.5);
    notifier.setMetodoPago(PaymentMethod(id: 1));

    await expectLater(
      notifier.submit(idPuntoVenta: 1, idEstacionVenta: 1, codigoMoneda: 'PEN', igvRate: _igv),
      throwsA(isA<Exception>()),
    );
    expect(repo.guardada, isNull);
    expect(notifier.state.submitting, isFalse);
  });

  group('Fase D: afectación, bonificación, descuento y lotes', () {
    test('una línea gratuita registra su valor pero no suma al total ni al IGV', () {
      final form = PurchaseFormState(fecha: DateTime(2026), items: [
        _linea('10', 11.8),
        _linea('10', 11.8).copyWith(afectacion: '15'),
      ]);
      expect(form.totalCompra(_igv), closeTo(23.6, 1e-9));
      expect(form.gratuito(_igv), closeTo(23.6, 1e-9));
      expect(form.montoIgv(_igv), closeTo(3.6, 1e-9));
    });

    test('el descuento por ítem baja el total y la base gravada', () {
      final form = PurchaseFormState(fecha: DateTime(2026), items: [
        _linea('10', 11.8).copyWith(descuento: 3.6),
      ]);
      expect(form.totalCompra(_igv), closeTo(20, 1e-9));
      expect(form.baseImponible(_igv), closeTo(20 / 1.18, 1e-9));
      expect(form.descuentoPorItem(), closeTo(3.6, 1e-9));
    });

    test('un descuento mayor al importe o una cantidad en 0 no se registran', () {
      expect(PurchaseFormState(fecha: DateTime(2026), items: [_linea('10', 1).copyWith(descuento: 5)])
          .errorItems(_igv), contains('supera'));
      expect(PurchaseFormState(fecha: DateTime(2026), items: [_linea('10', 1, cantidad: 0)])
          .errorItems(_igv), contains('cantidad'));
    });

    test('toda línea necesita precio: la gratuita, su valor referencial', () {
      expect(PurchaseFormState(fecha: DateTime(2026), items: [_linea('10', 0).copyWith(afectacion: '31')])
          .errorItems(_igv), contains('valor referencial'));
      expect(PurchaseFormState(fecha: DateTime(2026), items: [_linea('10', 0)])
          .errorItems(_igv), contains('precio'));
    });

    test('el payload lleva afectación, bonificación, descuento, lotes y conserva precioCompraIncImp', () async {
      final repo = _Repo();
      final notifier = PurchaseFormNotifier(repo)
        ..setProveedor(Supplier(id: 1))
        ..setMetodoPago(PaymentMethod(id: 1));
      notifier.addProduct(Product(
          id: 3, nombre: 'L', tipoAfectacion: '10', precioCompra: 11.8,
          precioCompraIncImp: false, validacionLote: true, tipoLote: 'LOTE'));
      notifier
        ..setCantidad(0, 2)
        ..setBonificada(0, 1)
        ..setDescuento(0, 3.6)
        ..setLotes(0, [LoteCompra(serie: 'L1', cantidad: 3, fechaVencimiento: DateTime(2027))]);
      await notifier.submit(idPuntoVenta: 1, idEstacionVenta: 1, codigoMoneda: 'PEN', igvRate: _igv);
      final compra = repo.guardada!;
      final item = compra.items!.single;
      expect(item.afectacionCompra, '10');
      expect(item.tasaIgvCompra, _igv);
      expect(item.cantidadBonificada, 1);
      expect(item.montoBase, closeTo(23.6, 1e-9));
      expect(item.montoDescuento, closeTo(3.6, 1e-9));
      expect(item.importeTotal, closeTo(20, 1e-9));
      expect(item.codigoDescuento, '00');
      expect(item.producto!.precioCompraIncImp, false);
      expect(item.producto!.tipoAfectacion, '10');
      expect(item.lotes!.single.cantidad, 3);
      expect(item.lotes!.single.lote!.serie, 'L1');
      expect(item.lotes!.single.lote!.tipoLote, 'LOTE');
      expect(compra.montoDescuento, closeTo(3.6, 1e-9));
      expect(compra.movimientoCaja!.pagos!.single.monto, closeTo(20, 1e-9));
    });

    test('la fecha de la compra viaja en UTC', () {
      final fecha = DateTime(2026, 12, 2, 15, 3);
      expect(Purchase(fecha: fecha).toJson()['fecha'], fecha.toUtc().toIso8601String());
      expect((Purchase(fecha: fecha).toJson()['fecha'] as String).endsWith('Z'), isTrue);
    });

    test('el vencimiento del lote viaja en UTC para no restar un día en el servidor', () {
      final vence = DateTime(2026, 12, 31);
      final json = BatchProduct(serie: 'L1', fechaVencimiento: vence).toJson();
      expect(json['fechaVencimiento'], vence.toUtc().toIso8601String());
      expect((json['fechaVencimiento'] as String).endsWith('Z'), isTrue);
    });
  });
}
