// Soporte de las pruebas adversariales de QA (pase 2026-12-04). Solo datos ficticios.
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teki_app/src/data/models/teki_model/config.dart';
import 'package:teki_app/src/data/models/teki_model/product.dart';
import 'package:teki_app/src/data/models/teki_model/product_price.dart';
import 'package:teki_app/src/data/models/teki_model/ticket_detail.dart';
import 'package:teki_app/src/domain/distribuidor/contexto_comercial.dart';
import 'package:teki_app/src/providers/sale/sale_provider.dart';
import '../support/envase_sale_fixture.dart';

export '../support/envase_sale_fixture.dart';

const contexto = ContextoComercial(activo: true, cabecera: 1, tipos: [
  {'id': 1, 'principal': true, 'categoria': 'POR_DEFECTO', 'nombre': 'Minorista'},
  {'id': 2, 'categoria': 'MAYOREO', 'nombre': 'Mayorista'},
  {'id': 3, 'categoria': 'ESPECIAL', 'nombre': 'Especial'},
]);

void silenciarLogs() {
  final original = debugPrint;
  setUp(() => debugPrint = (String? message, {int? wrapWidth}) {});
  tearDown(() => debugPrint = original);
}

SaleHarness venta({
  bool incIgv = true,
  String moneda = 'PEN',
  bool comercial = false,
  double recargo = 0,
  bool retornables = false,
  SaleMode modo = SaleMode.createVenta,
}) {
  final h = SaleHarness(initial(testLine(), incIgv: incIgv, moneda: moneda).copyWith(productsSales: []));
  addTearDown(h.dispose);
  h.ref.mode = modo;
  h.ref.session = testSesion.copyWith(
    comercial: comercial ? contexto : null,
    config: ConfigCompany(
      igv: .18,
      porcentajeRecargoPorItem: recargo,
      porcentajeRetencion: 0,
      permitirRetornoEnvase: retornables,
      inventario: true,
    ),
  );
  if (comercial) h.ref.sink.ticket = h.ref.sink.ticket.copyWith(tipoPrecioCabeceraId: 1);
  return h;
}

/// Caso histórico: tarifa S/118 (S/128 con recargo 10 %), mayoreo desde 5 uds a S/80.
Product historico({
  bool comercial = false,
  double recargo = 0,
  bool? igv = true,
  String afectacion = '10',
  bool segundoTramo = false,
  int id = 10,
  List<ProductPrice> extras = const [],
}) => Product(
  id: id,
  nombre: 'Producto $id',
  moneda: 'PEN',
  igv: igv,
  tipoAfectacion: afectacion,
  precioCompra: 40,
  preciosVenta: [
    ProductPrice(id: 41, tipoComercialId: comercial ? 1 : null, tipoPrecio: 'POR_DEFECTO', precio: recargo == 0 ? 118 : 128),
    ProductPrice(id: 42, tipoComercialId: comercial ? 2 : null, tipoPrecio: 'MAYOREO', unidadesMayoreo: 5, precio: 80),
    if (segundoTramo)
      ProductPrice(id: 44, tipoComercialId: comercial ? 2 : null, tipoPrecio: 'MAYOREO', unidadesMayoreo: 10, precio: 60),
    ...extras,
  ],
);

/// Segundo SKU sin mayoreo: S/50 (gravado, igv=true).
Product otroSku({bool comercial = false, int id = 77}) => Product(
  id: id,
  nombre: 'Otro $id',
  moneda: 'PEN',
  igv: true,
  tipoAfectacion: '10',
  precioCompra: 20,
  preciosVenta: [
    ProductPrice(id: 771, tipoComercialId: comercial ? 1 : null, tipoPrecio: 'POR_DEFECTO', precio: 50),
    ProductPrice(id: 772, tipoComercialId: comercial ? 2 : null, tipoPrecio: 'MAYOREO', unidadesMayoreo: 5, precio: 30),
  ],
);

/// Importes esperados fijados a mano desde la regla de negocio.
class Esperado {
  final double total, igv, cargos;
  const Esperado(this.total, this.igv, this.cargos);
  Esperado operator /(double d) => Esperado(total / d, igv / d, cargos / d);
  Esperado operator +(Esperado o) => Esperado(total + o.total, igv + o.igv, cargos + o.cargos);
  @override
  String toString() => 'total=$total igv=$igv cargos=$cargos';
}

/// Minorista del caso histórico. Alta sin «Inc. IGV»: 118 es base, IGV 21,24,
/// total 139,24 (con recargo: + 11,80 = 151,04). Alta con «Inc. IGV»: 118 es
/// el cobro (base 100, IGV 18; con recargo tarifa 128 = 100 + 18 + 10).
Esperado minorista(double q, double recargo, {bool altaNeta = true}) => altaNeta
    ? Esperado(q * (recargo == 0 ? 139.24 : 151.04), q * 21.24, q * (recargo == 0 ? 0 : 11.8))
    : Esperado(q * (recargo == 0 ? 118 : 128), q * 18, q * (recargo == 0 ? 0 : 10));

/// Mayoreo: la tarifa es el cobro final por unidad (incluye IGV y recargo).
/// Sin recargo: IGV = 18/118 del cobro. Con 10 %: base = cobro/1,28; IGV 18 %; recargo 10 %.
Esperado mayoreo(double q, double recargo, {double tarifa = 80}) {
  final cobro = q * tarifa;
  if (recargo == 0) return Esperado(cobro, cobro * 18 / 118, 0);
  final base = cobro / 1.28;
  return Esperado(cobro, base * .18, base * .10);
}

void esperar(SaleHarness h, Esperado e, {String? paso}) {
  final t = h.ref.sink.ticket;
  final r = paso == null ? null : 'paso: $paso';
  expect(t.totalVenta, closeTo(e.total, 1e-6), reason: r == null ? 'total' : '$r (total)');
  expect(t.totalIgv ?? 0, closeTo(e.igv, 1e-6), reason: r == null ? 'igv' : '$r (igv)');
  expect(t.otrosCargos ?? 0, closeTo(e.cargos, 1e-6), reason: r == null ? 'recargo' : '$r (recargo)');
}

/// Foto de los campos de cobro de una línea, para comparar que no cambió.
Map<String, Object?> foto(TicketDetail l) => {
  'cantidad': l.cantidad,
  'pvu': l.precioVentaUnitario?.toStringAsFixed(6),
  'vu': l.valorUnitario?.toStringAsFixed(6),
  'total': l.precioTotal?.toStringAsFixed(6),
  'igv': l.igv?.toStringAsFixed(6),
  'afectacion': l.codigoTipoAfectacionIgv,
  'origen': l.origenPrecio,
  'manual': l.precioManual,
  'tarifa': l.productoPrecioId,
  'tipo': l.tipoComercialId,
};

void quitar(SaleHarness h, int index) =>
    h.reemplazarLineasComerciales([...h.snapshot.productsSales]..removeAt(index));

/// Importe que muestra el formulario de la línea según la vista.
double visible(SaleHarness h, int i) => (h.snapshot.incIgv
    ? h.snapshot.productsSales[i].precioVentaUnitario
    : h.snapshot.productsSales[i].valorUnitario)!;

/// Confirma el formulario de todas las líneas cambiando solo la cantidad de [index].
void formulario(SaleHarness h, int index, double cantidad) => h.syncAllProductsFromForms([
  for (var i = 0; i < h.snapshot.productsSales.length; i++)
    {
      'description': h.snapshot.productsSales[i].descripcion ?? '',
      'quantity': i == index ? cantidad : h.snapshot.productsSales[i].cantidad,
      'price': visible(h, i),
    },
]);

/// Simula guardar y reabrir un documento (JSON) con la misma secuencia que
/// `loadInitialData`/`PedidoForm`: líneas, modo IGV y moneda del documento.
SaleHarness reabrir(
  SaleHarness origen, {
  required bool conservarPactos,
  bool comercial = false,
  double recargo = 0,
  bool retornables = false,
  SaleMode modo = SaleMode.editVenta,
  bool conIdDeDetalle = false,
}) {
  final h = venta(comercial: comercial, recargo: recargo, retornables: retornables, modo: modo);
  var n = 500;
  final lineas = origen.snapshot.productsSales.map((l) => TicketDetail.fromJson({
    ...l.toJson(),
    if (conIdDeDetalle) 'detalleOrigenId': ++n,
    'producto': l.producto?.toJson(),
  })).toList();
  final moneda = origen.snapshot.currency!.codigoMoneda!;
  h.setProductsSaleEntity(lineas, monedaOrigen: moneda, conservarPactos: conservarPactos);
  h.setIncIgv(origen.snapshot.incIgv);
  h.setCurrency(moneda);
  return h;
}

List<List<T>> permutaciones<T>(List<T> xs) {
  if (xs.length <= 1) return [xs];
  return [
    for (var i = 0; i < xs.length; i++)
      for (final p in permutaciones([...xs]..removeAt(i))) [xs[i], ...p],
  ];
}

class Paso {
  final String nombre;
  final void Function(SaleHarness h) run;
  const Paso(this.nombre, this.run);
  @override
  String toString() => nombre;
}
