import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:teki_app/src/providers/sale/credito_cuotas.dart';
import 'package:teki_app/src/data/models/teki_model/batch_product.dart';
import 'package:teki_app/src/data/models/teki_model/batch_product_purchase.dart';
import 'package:teki_app/src/data/models/teki_model/cash_register_detail.dart';
import 'package:teki_app/src/data/models/teki_model/currency.dart';
import 'package:teki_app/src/data/models/teki_model/office.dart';
import 'package:teki_app/src/data/models/teki_model/payment_detail.dart';
import 'package:teki_app/src/data/models/teki_model/payment_method.dart';
import 'package:teki_app/src/data/models/teki_model/product.dart';
import 'package:teki_app/src/data/models/teki_model/purchase.dart';
import 'package:teki_app/src/data/models/teki_model/purchase_detail.dart';
import 'package:teki_app/src/data/models/teki_model/supplier.dart';
import 'package:teki_app/src/data/models/teki_model/sale_station.dart';
import 'package:teki_app/src/data/models/teki_model/ticket_fee.dart';
import 'package:teki_app/src/data/repositories/purchases_repository_impl.dart';
import 'package:teki_app/src/domain/repositories/purchases_repository.dart';
import 'package:teki_app/src/utils/formats.dart';
import 'package:teki_app/src/utils/moneda.dart';

const Object _noValue = Object();

/// Moneda del producto; vacía o nula es la moneda por defecto.
String monedaDeProducto(Product product, {String porDefecto = 'PEN'}) {
  final moneda = product.moneda;
  return moneda == null || moneda.isEmpty ? porDefecto : moneda;
}

/// Afectaciones de una línea de compra (como la web): las gratuitas no suman al total.
const Map<String, String> afectacionesCompra = {
  '10': 'Gravado',
  '20': 'Exonerado',
  '30': 'Inafecto',
  '15': 'Gratuito gravado (bonificación)',
  '21': 'Gratuito exonerado',
  '31': 'Gratuito inafecto (bonificación)',
};

/// Afectación inicial de la línea: la del producto, o gravado si no es de compra.
String afectacionInicial(Product product) {
  final afectacion = product.tipoAfectacion;
  return afectacion != null && afectacionesCompra.containsKey(afectacion)
      ? afectacion
      : '10';
}

/// Lote o serie que ingresa con la compra.
class LoteCompra {
  final String serie;
  final double cantidad;
  final DateTime? fechaVencimiento;

  const LoteCompra({
    required this.serie,
    this.cantidad = 1,
    this.fechaVencimiento,
  });
}

/// Línea del formulario de compra.
class PurchaseFormItem {
  static int _siguienteClave = 0;

  /// Clave estable de la línea: los campos siguen a su línea al quitar otra.
  final int clave;
  final Product product;
  final double cantidad;
  final double precioCompra; // según incIgv: con o sin impuesto
  final String afectacion;
  final double cantidadBonificada;
  final double descuento; // monto, sobre el importe de la línea
  final List<LoteCompra> lotes;

  PurchaseFormItem({
    required this.product,
    this.cantidad = 1,
    this.precioCompra = 0,
    String? afectacion,
    this.cantidadBonificada = 0,
    this.descuento = 0,
    this.lotes = const [],
    int? clave,
  })  : afectacion = afectacion ?? afectacionInicial(product),
        clave = clave ?? _siguienteClave++;

  PurchaseFormItem copyWith({
    double? cantidad,
    double? precioCompra,
    String? afectacion,
    double? cantidadBonificada,
    double? descuento,
    List<LoteCompra>? lotes,
  }) =>
      PurchaseFormItem(
        clave: clave,
        product: product,
        cantidad: cantidad ?? this.cantidad,
        precioCompra: precioCompra ?? this.precioCompra,
        afectacion: afectacion ?? this.afectacion,
        cantidadBonificada: cantidadBonificada ?? this.cantidadBonificada,
        descuento: descuento ?? this.descuento,
        lotes: lotes ?? this.lotes,
      );

  /// Solo una línea gravada lleva IGV en los totales.
  bool get gravado => afectacion == '10';

  /// Como la web: el precio de una gravada (también la gratuita gravada) se refiere con IGV.
  bool get referenciaConIgv => gravado || RegExp(r'^1[1-6]$').hasMatch(afectacion);

  /// Onerosa: se paga. Las gratuitas registran su valor referencial pero no suman.
  bool get onerosa => const ['10', '20', '30'].contains(afectacion);

  bool get requiereLotes => product.validacionLote == true;

  /// Unidades físicas que ingresan (pagadas + bonificadas) por el factor.
  double get cantidadInventario =>
      (cantidad + cantidadBonificada) * (product.factor ?? 1);

  double get totalLotes => lotes.fold(0.0, (s, l) => s + l.cantidad);

  /// Precio final unitario que se registra (con IGV si se refiere con IGV).
  double precioFinal(bool incIgv, double igvRate) =>
      referenciaConIgv && !incIgv ? precioCompra * (1 + igvRate) : precioCompra;

  /// Precio unitario sin IGV.
  double precioNeto(bool incIgv, double igvRate) => referenciaConIgv
      ? precioFinal(incIgv, igvRate) / (1 + igvRate)
      : precioFinal(incIgv, igvRate);

  /// Importe antes del descuento (0 en una gratuita).
  double montoBase(bool incIgv, double igvRate) =>
      onerosa ? cantidad * precioFinal(incIgv, igvRate) : 0;

  /// Importe que se paga por la línea.
  double importe(bool incIgv, double igvRate) =>
      montoBase(incIgv, igvRate) - (onerosa ? descuento : 0);

  /// Valor referencial de una línea gratuita.
  double valorGratuito(bool incIgv, double igvRate) =>
      onerosa ? 0 : cantidad * precioFinal(incIgv, igvRate);
}

class PurchaseFormState {
  final Supplier? proveedor;
  final String tipoComprobante; // 01 factura / 03 boleta / NV nota de venta
  final String comprobante;
  final DateTime fecha;
  final String tipoCompra; // CONTADO | CREDITO
  final int diasCredito;
  final bool incIgv;
  final PaymentMethod? metodoPago;
  final List<PurchaseFormItem> items;
  final String observacion;
  final bool submitting;

  PurchaseFormState({
    this.proveedor,
    this.tipoComprobante = '01',
    this.comprobante = '',
    required this.fecha,
    this.tipoCompra = 'CONTADO',
    this.diasCredito = 15,
    this.incIgv = true,
    this.metodoPago,
    this.items = const [],
    this.observacion = '',
    this.submitting = false,
  });

  PurchaseFormState copyWith({
    Object? proveedor = _noValue,
    String? tipoComprobante,
    String? comprobante,
    DateTime? fecha,
    String? tipoCompra,
    int? diasCredito,
    bool? incIgv,
    Object? metodoPago = _noValue,
    List<PurchaseFormItem>? items,
    String? observacion,
    bool? submitting,
  }) =>
      PurchaseFormState(
        proveedor:
            proveedor == _noValue ? this.proveedor : proveedor as Supplier?,
        tipoComprobante: tipoComprobante ?? this.tipoComprobante,
        comprobante: comprobante ?? this.comprobante,
        fecha: fecha ?? this.fecha,
        tipoCompra: tipoCompra ?? this.tipoCompra,
        diasCredito: diasCredito ?? this.diasCredito,
        incIgv: incIgv ?? this.incIgv,
        metodoPago: metodoPago == _noValue
            ? this.metodoPago
            : metodoPago as PaymentMethod?,
        items: items ?? this.items,
        observacion: observacion ?? this.observacion,
        submitting: submitting ?? this.submitting,
      );

  /// Total de la compra: importe de las líneas onerosas menos sus descuentos.
  double totalCompra(double igvRate) =>
      items.fold(0.0, (s, it) => s + it.importe(incIgv, igvRate));

  /// Base de las líneas gravadas, sin IGV.
  double baseImponible(double igvRate) => items
      .where((it) => it.gravado)
      .fold(0.0, (s, it) => s + it.importe(incIgv, igvRate) / (1 + igvRate));

  /// Importe de las líneas exoneradas o inafectas (no llevan IGV).
  double noGravado(double igvRate) => items
      .where((it) => it.onerosa && !it.gravado)
      .fold(0.0, (s, it) => s + it.importe(incIgv, igvRate));

  /// Valor referencial de las líneas gratuitas (no se paga).
  double gratuito(double igvRate) =>
      items.fold(0.0, (s, it) => s + it.valorGratuito(incIgv, igvRate));

  /// Suma de los descuentos por ítem, sin el ruido del punto flotante: el
  /// backend la compara en BigDecimal con la suma exacta de cada línea.
  double descuentoPorItem() {
    final suma = items.where((it) => it.onerosa).fold(0.0, (s, it) => s + it.descuento);
    return (suma * 1e6).round() / 1e6;
  }

  double montoIgv(double igvRate) =>
      totalCompra(igvRate) - baseImponible(igvRate) - noGravado(igvRate);

  /// Motivo por el que la compra no se puede registrar todavía, o null.
  String? errorItems(double igvRate) {
    for (final it in items) {
      final nombre = it.product.nombre ?? 'un producto';
      if (it.cantidad <= 0) return 'Ingresa la cantidad de $nombre';
      // Una gratuita también lleva su valor referencial: el backend lo usa para
      // repartir el costo de la bonificación.
      if (it.precioCompra <= 0) {
        return it.onerosa
            ? 'Ingresa el precio de compra de $nombre'
            : 'Ingresa el valor referencial de $nombre';
      }
      // Como el backend (BigDecimal): el descuento no puede pasar el importe; solo
      // se tolera el ruido del punto flotante. Una gratuita no lleva descuento.
      if (it.onerosa && (it.descuento < 0 || it.descuento > it.montoBase(incIgv, igvRate) + 1e-9)) {
        return 'El descuento de $nombre supera su importe';
      }
      if (it.requiereLotes && !mismaCantidad(it.totalLotes, it.cantidadInventario)) {
        return '${it.product.tipoLote == 'SERIE' ? 'Las series' : 'Los lotes'} de $nombre '
            'deben sumar ${formatCantidad(it.cantidadInventario)}';
      }
    }
    return null;
  }
}

class PurchaseFormNotifier extends StateNotifier<PurchaseFormState> {
  final PurchasesRepository _repo;

  PurchaseFormNotifier(this._repo)
      : super(PurchaseFormState(fecha: DateTime.now()));

  void setProveedor(Supplier? proveedor) =>
      state = state.copyWith(proveedor: proveedor);

  void setTipoComprobante(String tipo) =>
      state = state.copyWith(tipoComprobante: tipo);

  void setComprobante(String value) =>
      state = state.copyWith(comprobante: value);

  void setFecha(DateTime fecha) => state = state.copyWith(fecha: fecha);

  void setTipoCompra(String tipo) => state = state.copyWith(tipoCompra: tipo);

  void setDiasCredito(int dias) => state = state.copyWith(diasCredito: dias);

  void setIncIgv(bool value) => state = state.copyWith(incIgv: value);

  void setMetodoPago(PaymentMethod? metodo) =>
      state = state.copyWith(metodoPago: metodo);

  void setObservacion(String value) =>
      state = state.copyWith(observacion: value);

  /// Agrega el producto; devuelve el motivo si no se puede agregar.
  /// [igvRate] es la tasa de la compra: con ella se deriva el precio sin IGV, como la web.
  String? addProduct(Product product, {double igvRate = 0.18}) {
    if (state.items.any((it) => it.product.id == product.id)) {
      return '${product.nombre} ya está agregado';
    }
    final item = PurchaseFormItem(product: product);
    // Precarga el último precio de compra con el sentido del switch. Como la web,
    // «sin IGV» en una gravada sale del precio con IGV y la tasa de la compra
    // (el neto guardado puede faltar, ser 0 o venir de la tasa reducida de ventas).
    // Un producto en otra moneda tiene el costo en esa moneda: se digita en soles.
    final otraMoneda = monedaDeProducto(product) != 'PEN';
    final ultimo = product.precioCompra ?? 0;
    final precioCompra = otraMoneda
        ? 0.0
        : !state.incIgv && item.referenciaConIgv
            ? ultimo / (1 + igvRate)
            : ultimo;
    state = state.copyWith(items: [
      ...state.items,
      item.copyWith(precioCompra: precioCompra),
    ]);
    return null;
  }

  void _cambiar(int index, PurchaseFormItem Function(PurchaseFormItem) cambio) {
    final list = [...state.items];
    list[index] = cambio(list[index]);
    state = state.copyWith(items: list);
  }

  void setCantidad(int index, double cantidad) =>
      _cambiar(index, (it) => it.copyWith(cantidad: cantidad));

  void setPrecio(int index, double precio) =>
      _cambiar(index, (it) => it.copyWith(precioCompra: precio));

  void setAfectacion(int index, String afectacion) => _cambiar(index, (it) {
        final cambiada = it.copyWith(afectacion: afectacion);
        // Una gratuita no lleva descuento: si quedara, el campo se deshabilita y
        // ya no se podría borrar.
        return cambiada.onerosa ? cambiada : cambiada.copyWith(descuento: 0);
      });

  void setBonificada(int index, double cantidad) =>
      _cambiar(index, (it) => it.copyWith(cantidadBonificada: cantidad));

  void setDescuento(int index, double monto) =>
      _cambiar(index, (it) => it.copyWith(descuento: monto));

  void setLotes(int index, List<LoteCompra> lotes) =>
      _cambiar(index, (it) => it.copyWith(lotes: lotes));

  void removeAt(int index) {
    final list = [...state.items]..removeAt(index);
    state = state.copyWith(items: list);
  }

  void reset() => state = PurchaseFormState(fecha: DateTime.now());

  /// Registra la compra espejando el formToModel de la web: CONTADO manda
  /// movimientoCaja.pagos; CREDITO manda diasCredito + una cuota única.
  Future<void> submit({
    required int idPuntoVenta,
    required int idEstacionVenta,
    required String codigoMoneda,
    required double igvRate,
    List<Currency> monedas = const [],
  }) async {
    state = state.copyWith(submitting: true);
    try {
      // FIX CC/CP: el total viaja redondeado a 2 decimales; el backend valida
      // que las cuotas igualen el total de la compra (tolerancia 1 centavo).
      final total = CreditoCuotas.round2(state.totalCompra(igvRate));
      final items = state.items.map((it) {
        final precioConIgv = it.precioFinal(state.incIgv, igvRate);
        final precioNeto = it.precioNeto(state.incIgv, igvRate);
        // Como la web: el costo del catálogo va en la moneda del producto, convertido con el tipo de cambio.
        final monedaProducto = monedaDeProducto(it.product, porDefecto: codigoMoneda);
        double aProducto(double monto) =>
            convertirMoneda(monto, codigoMoneda, monedaProducto, monedas);
        final montoBase = it.montoBase(state.incIgv, igvRate);
        final descuento = it.onerosa ? it.descuento : 0.0;
        return PurchaseDetail(
          producto: Product(
            id: it.product.id,
            nombre: it.product.nombre,
            moneda: monedaProducto,
            factor: it.product.factor ?? 1,
            precioCompra: aProducto(precioConIgv),
            precioCompraNeto: aProducto(precioNeto),
            // Como la web: la compra conserva cómo guarda el producto su costo.
            precioCompraIncImp: it.product.precioCompraIncImp ?? true,
            monedaReferencial: codigoMoneda,
            precioCompraReferencial: precioConIgv,
            // El backend calcula totalCompra filtrando por tipoAfectacion y
            // valida el tipoProducto: sin estos campos el total sale 0 / NPE.
            tipoAfectacion: it.product.tipoAfectacion ?? '10',
            tipoProducto: it.product.tipoProducto,
            preciosVenta: const [],
          ),
          cantidad: it.cantidad,
          factor: it.product.factor ?? 1,
          precioCompra: precioConIgv,
          precioCompraNeto: precioNeto,
          importeTotal: montoBase - descuento,
          // Como la web (flujo nuevo): la afectación va en la línea y no cambia la del catálogo.
          afectacionCompra: it.afectacion,
          tasaIgvCompra: igvRate,
          cantidadBonificada: it.cantidadBonificada > 0 ? it.cantidadBonificada : null,
          montoBase: descuento > 0 ? montoBase : null,
          montoDescuento: descuento > 0 ? descuento : null,
          porcentajeDescuento:
              descuento > 0 && montoBase > 0 ? descuento / montoBase : null,
          codigoDescuento: descuento > 0 ? '00' : null,
          lotes: [
            for (final lote in it.lotes)
              BatchProductPurchase(
                cantidad: lote.cantidad,
                lote: BatchProduct(
                  tipoLote: it.product.tipoLote,
                  serie: lote.serie,
                  cantidad: lote.cantidad,
                  fechaVencimiento: lote.fechaVencimiento,
                  // Como la web: el lote guarda el costo por unidad de inventario.
                  precioCompra: aProducto(precioConIgv) /
                      ((it.product.factor ?? 0) > 0 ? it.product.factor! : 1),
                ),
              ),
          ],
        );
      }).toList();

      final esContado = state.tipoCompra == 'CONTADO';
      final descuentoPorItem = state.descuentoPorItem();
      final purchase = Purchase(
        tipoComprobante: state.tipoComprobante,
        comprobante:
            state.comprobante.trim().isEmpty ? null : state.comprobante.trim(),
        fecha: state.fecha,
        fechaEntrega: state.fecha,
        tipoCompra: state.tipoCompra,
        tipoOperacion: 'COMPRA',
        puntoVenta: Office(id: idPuntoVenta),
        estacionVenta: SaleStation(id: idEstacionVenta),
        proveedor: state.proveedor,
        numeroDocumentoProveedor: state.proveedor?.numeroDocumento,
        nombreProveedor: state.proveedor?.razonSocial,
        codigoMoneda: codigoMoneda,
        incIgv: true,
        igv: igvRate,
        diasCredito: esContado ? null : state.diasCredito,
        observacion:
            state.observacion.trim().isEmpty ? null : state.observacion.trim(),
        movimientoCaja: esContado
            ? CashRegisterDetail(pagos: [
                // Paridad con la venta móvil/web: formaPago y nombre vienen
                // del método (la caja y el arqueo agrupan por esos campos).
                PaymentDetail(
                  metodoPago: state.metodoPago,
                  formaPago: state.metodoPago?.formaPago,
                  nombre: state.metodoPago?.nombre,
                  tipoTarjeta: state.metodoPago?.tipoTarjeta,
                  monto: total,
                  montoPagado: total,
                ),
              ])
            : null,
        cuotas: esContado
            ? null
            : [
                TicketFee(
                  numero: 1,
                  fecha: state.fecha.add(Duration(days: state.diasCredito)),
                  monto: total,
                ),
              ],
        items: items,
        // Como la web: los descuentos por ítem se resumen en la cabecera.
        montoBase: descuentoPorItem > 0
            ? state.items.fold<double>(0.0, (s, it) => s + it.montoBase(state.incIgv, igvRate))
            : null,
        montoDescuento: descuentoPorItem > 0 ? descuentoPorItem : null,
        descuentoPorItem: descuentoPorItem > 0 ? descuentoPorItem : null,
      );

      await _repo.savePurchase(purchase);
      reset();
    } catch (e) {
      state = state.copyWith(submitting: false);
      rethrow;
    }
  }
}

final purchaseFormProvider = StateNotifierProvider.autoDispose<
        PurchaseFormNotifier, PurchaseFormState>(
    (ref) => PurchaseFormNotifier(PurchasesRepositoryImpl()));
