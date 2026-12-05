import 'package:flutter_test/flutter_test.dart';
import 'package:teki_app/src/data/models/teki_model/office.dart';
import 'package:teki_app/src/data/models/teki_model/product.dart';
import 'package:teki_app/src/data/models/teki_model/product_price.dart';
import 'package:teki_app/src/utils/price.dart';

Product _producto(String? afectacion, bool? igv) => Product(
      id: 1,
      tipoAfectacion: afectacion,
      igv: igv,
      preciosVenta: [ProductPrice(tipoPrecio: 'POR_DEFECTO', precio: 10)],
    );

void main() {
  test('la conversión anterior no decide la afectación fiscal', () {
    expect(conviertePrecioRegistrado(_producto('10', false)), isTrue);
    expect(conviertePrecioRegistrado(_producto(null, null)), isTrue);
    expect(conviertePrecioRegistrado(_producto('10', true)), isFalse);
    expect(conviertePrecioRegistrado(_producto('20', false)), isTrue);
    expect(conviertePrecioRegistrado(_producto('30', null)), isTrue);
  });

  test('el importe automático del exonerado antiguo se conserva', () {
    final pv = Office(id: 1);
    expect(getPriceProduct(_producto('20', false), pv, {'igv': 0.18}), closeTo(11.8, 1e-9));
    expect(getPriceProduct(_producto('10', false), pv, {'igv': 0.18}), closeTo(11.8, 1e-9));
  });

  test('esGravado: vacío o 10 es gravado; exonerado e inafecto no', () {
    expect(esGravado(null), isTrue);
    expect(esGravado(''), isTrue);
    expect(esGravado('10'), isTrue);
    expect(esGravado('20'), isFalse);
    expect(esGravado('30'), isFalse);
  });
}
