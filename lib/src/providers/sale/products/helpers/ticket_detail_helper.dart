import 'package:uuid/uuid.dart';
import 'package:get/get.dart';
import 'package:teki_app/src/data/models/general/exchange.dart';
import 'package:teki_app/src/data/models/teki_model/currency.dart';
import 'package:teki_app/src/data/models/teki_model/customer.dart';
import 'package:teki_app/src/data/models/teki_model/product.dart';
import 'package:teki_app/src/data/models/teki_model/product_price.dart';
import 'package:teki_app/src/data/models/teki_model/ticket_detail.dart';
import 'package:teki_app/src/providers/config/config.dart';
import 'package:teki_app/src/providers/sale/products/products_sales_provider.dart';
import 'package:teki_app/src/providers/sale/sale_provider.dart';
import 'package:teki_app/src/utils/notifications.dart';
import 'package:teki_app/src/utils/price.dart';

TicketDetail getTicketDetail({
  required Product product,
  required SesionState sesion,
  double? quantity = 1,
  bool isQuotation = false,
  double? precioManual,
}) {
  // Envase retornable: al agregar, el canje viene activo por defecto con su
  // tarifa "para canje" (paridad web). Las cotizaciones no lo manejan.
  final bool devolvioEnvase = manejaEnvaseRetornable(
    product,
    sesion,
    isQuotation: isQuotation,
  );
  final price = precioManual ?? getAutomaticPrice(
    product,
    sesion,
    quantity ?? 1,
    conCanje: devolvioEnvase,
  );
  final comercial = sesion.comercial;
  final contenido = devolvioEnvase && comercial?.activo == true
      ? tarifaContenidoEnvase(product, sesion, quantity ?? 1) : null;
  final precioAplicado = precioManual == null
      ? contenido ?? comercial?.elegir(product, sesion.office?.id, quantity ?? 1) : null;
  final idTipo = precioManual == null ? precioAplicado?.tipoComercialId : (devolvioEnvase ? null : comercial?.cabecera);
  final tipo = comercial?.tipo(idTipo);
  return TicketDetail(uuid: const Uuid().v4(),
    tipoPrecioInicialId: comercial?.cabecera,
    tipoComercialId: idTipo,
    tipoComercialNombre: tipo?['nombre'] as String?,
    tipoComercialCategoria: tipo?['categoria'] as String?,
    productoPrecioId: precioAplicado?.id, precioReferencia: precioAplicado?.precio,
    origenPrecio:precioManual!=null?'MANUAL':comercial?.activo == true ? 'AUTOMATICO' : null,
    precioManual:precioManual!=null,
    cantidad: quantity,
    montoOriginal: price,
    precioVentaUnitario: price,
    devolvioEnvase: devolvioEnvase ? true : null,
    codigoProducto: product.codigo,
    codigoUnidadMedida: product.unidad?.codigo ?? '',
    precioCompraUnitario: product.precioCompra ?? 0,
    valorUnitario: 0,
    // Paridad web: prioridad al default del punto de venta (p. ej. exonerado
    // en Amazonía), luego la afectación del producto y '10' (Gravado -
    // Operación Onerosa) como último recurso. Un '' rompería el lookup
    // del catálogo 07 en calculoTotal.
    codigoTipoAfectacionIgv:
        sesion.office?.codigoAfectacionPorDefecto ??
        product.tipoAfectacion ??
        '10',
    tieneImpuestoBolsas: product.tieneImpuestoBolsas ?? false,
    porcentajeDescuentoGlobal: 0,
    porcentajeOtrosCargos: product.tipoProducto == 'PLAN'
        ? product.porcentajeOtrosCargos
        : null,
    esAnticipo: null,
    producto: product,
    despachos: [],
    descuento: 0,
    codigoDescuento: null,
    monedaOriginal: product.moneda,
    descripcion: product.nombre ?? '',
  );
}

/// Todo precio manual o pactado conserva su importe al cambiar cantidad.
/// El mayoreo tradicional conserva su selección automática por cantidad.
bool conservaPrecioAlCambiarCantidad(TicketDetail linea, SesionState sesion,
    {bool isPedido = false, bool isQuotation = false}) =>
    linea.esBonificacion == true ||
    ['ACCIONES', 'MANUAL', 'PACTADO'].contains(linea.origenPrecio) ||
    (linea.origenPrecio == null && linea.precioManual);

TicketDetail changeQtyTicketDetail({
  required TicketDetail ticketDetail,
  required double quantity,
  required SesionState sesion,
  bool isQuotation = false,
  bool isPedido = false,
}) {
  if (conservaPrecioAlCambiarCantidad(ticketDetail, sesion,
      isPedido: isPedido, isQuotation: isQuotation)) {
    return ticketDetail.copyWith(cantidad: quantity);
  }
  sesion = sesionParaLinea(ticketDetail, sesion);
  final producto = ticketDetail.producto!;
  final conCanje = ticketDetail.devolvioEnvase == true || ticketDetail.prestamoEnvase == true;
  final newPrice = getAutomaticPrice(producto, sesion, quantity, conCanje: conCanje);
  final comercial = sesion.comercial;
  final contenido = comercial?.activo == true && conCanje ? tarifaContenidoEnvase(producto, sesion, quantity) : null;
  final precio = contenido ?? comercial?.elegir(producto, sesion.office?.id, quantity);
  final tipo = comercial?.tipo(precio?.tipoComercialId);
  return ticketDetail.copyWith(
    reemplazarAtribucionPrecio: comercial?.activo == true,
    tipoComercialId: precio?.tipoComercialId, tipoComercialNombre: tipo?['nombre'] as String?,
    tipoComercialCategoria: tipo?['categoria'] as String?, productoPrecioId: precio?.id,
    precioReferencia: precio?.precio,
    origenPrecio: comercial?.activo == true ? 'AUTOMATICO' : null,
    cantidad: quantity,
    precioVentaUnitario: newPrice,
    montoOriginal: newPrice,
  );
}

double exchange(Exchance model, List<Currency> currencies) {
  if (model.montoOrigen == null) {
    model.copyWith(monto: 0);
  }
  final Currency monedaOrigen = currencies.firstWhere(
    (c) => c.codigoMoneda == model.codigoMonedaOrigen && c.tipoCambio != null,
  );
  if (monedaOrigen.isNull) {
    final messageError =
        'Debe registrar el tipo de cambio para la moneda ${model.codigoMonedaDestino}';
    errorNotification(messageError);
    throw Exception(messageError);
  }
  final Currency monedaDestino = currencies.firstWhere(
    (c) => c.codigoMoneda == model.codigoMonedaDestino && c.tipoCambio != null,
  );
  if (monedaDestino.isNull) {
    final messageError =
        'Debe registrar el tipo de cambio para la moneda ${model.codigoMonedaDestino}';
    errorNotification(messageError);
    throw Exception(messageError);
  }
  final montoEnMonedaNacional =
      (model.montoOrigen ?? 1).toDouble() *
      (monedaOrigen.tipoCambio ?? 1).toDouble();
  return montoEnMonedaNacional / monedaDestino.tipoCambio!;
}

ProductsSaleState setPrice(
  ProductsSaleState state,
  int index,
  double price,
  bool incIgv,
  bool compra,
) {
  final existingTicketDetail = state.productsSales[index];
  final updatedTicketDetail = incIgv
      ? existingTicketDetail.copyWith(precioVentaUnitario: price)
      : compra
      ? existingTicketDetail.copyWith(precioCompraUnitario: price)
      : existingTicketDetail.copyWith(valorUnitario: price);
  return state.copyWith(
    productsSales: List.from(state.productsSales)
      ..[index] = updatedTicketDetail,
  );
}

ProductsSaleState setPriceExchange({
  required List<Currency> currencies,
  required Currency currency,
  required String monedaOrigen,
  required String monedaDestino,
  required double monto,
  required ProductsSaleState state,
  required int index,
  required SesionState sesion,
  bool montoEnBaseDeVenta = false,
  bool montoBruto = false,
}) {
  final product = state.productsSales[index].producto;
  final Exchance tipoCambioRequest = Exchance(
    codigoMonedaOrigen: monedaOrigen,
    codigoMonedaDestino: monedaDestino,
    montoOrigen: monto,
  );
  final precioVentaUnitario = exchange(tipoCambioRequest, currencies);
  if (state.incIgv) {
    return setPrice(state, index, precioVentaUnitario, true, false);
  } else {
    if (montoBruto) {
      final afectacion = afectacionVistaNeta(state.productsSales[index], sesion);
      final factorIgv = esGravado(afectacion) ? 1 + (sesion.config?.igv ?? 0) : 1.0;
      return setPrice(state, index, precioVentaUnitario / factorIgv, false, false);
    }
    if (!montoEnBaseDeVenta && product != null && conviertePrecioRegistrado(product)) {
      return setPrice(
        state,
        index,
        precioVentaUnitario / (1 + sesion.config!.igv!),
        false,
        false,
      );
    } else {
      return setPrice(state, index, precioVentaUnitario, false, false);
    }
  }
}

ProductsSaleState setPurchasePriceExchange({
  required List<Currency> currencies,
  required Currency currency,
  required String monedaOrigen,
  required String monedaDestino,
  required double? monto,
  required ProductsSaleState state,
  required int index,
  required SesionState sesion,
}) {
  final Exchance tipoCambioRequest = Exchance(
    codigoMonedaOrigen: monedaOrigen,
    codigoMonedaDestino: monedaDestino,
    montoOrigen: monto ?? 0,
  );
  final precioCompraUnitario = exchange(tipoCambioRequest, currencies);
  return setPrice(state, index, precioCompraUnitario, false, true);
}

// ─── Envases retornables (paridad con emitir-comprobante de la web) ────────

enum ModoEnvase { canje, venta, prestamo }

/// Empresa con retorno de envases y producto configurado con su envase.
/// Afectación que convierte un precio final de catálogo en valor sin IGV.
/// Con producto manda la del catálogo: si el cajero exonera la línea en vista
/// sin IGV, el valor mostrado no cambia al recalcular la tarifa. Los envases
/// retornables y las líneas libres siguen la afectación de la línea.
String? afectacionVistaNeta(TicketDetail linea, SesionState sesion) {
  final producto = linea.producto;
  if (producto == null || productoConEnvase(producto, sesion)) return linea.codigoTipoAfectacionIgv;
  return sesion.office?.codigoAfectacionPorDefecto ?? producto.tipoAfectacion ?? '10';
}

bool productoConEnvase(Product? product, SesionState sesion) =>
    sesion.config?.permitirRetornoEnvase == true &&
    product?.envaseRetornable == true &&
    product?.productoEnvase?.id != null;

/// La línea muestra y envía la modalidad de envase. Nunca en cotización.
bool manejaEnvaseRetornable(
  Product? product,
  SesionState sesion, {
  required bool isQuotation,
}) => !isQuotation && productoConEnvase(product, sesion);

/// Préstamo: solo ventas directas (factura, boleta, nota de venta) con
/// inventario, fuera de cuentas de restaurante.
bool puedePrestarEnvase(
  TicketProvider sale,
  SesionState sesion,
  List<TicketDetail> lines,
) =>
    !sale.isQuotation &&
    sesion.config?.inventario == true &&
    const {'01', '03', 'NV'}.contains(sale.ticket.tipoComprobante) &&
    sale.ticket.cuentaRestaurante == null &&
    !lines.any((td) => td.comandaDetalle != null);

/// El préstamo queda a nombre de un cliente identificado, nunca el por defecto.
bool clienteRegistradoParaEnvase(Customer? cliente, SesionState sesion) {
  final predeterminado = sesion.config?.clientePorDefectoData;
  final documento = cliente?.numeroDocumento?.trim() ?? '';
  return cliente?.id != null &&
      documento.isNotEmpty &&
      cliente?.porDefecto != true &&
      !(predeterminado?.id != null && cliente?.id == predeterminado?.id) &&
      !(predeterminado?.numeroDocumento != null &&
          documento == predeterminado?.numeroDocumento);
}

/// Consultar préstamos desde la venta: mismos requisitos que el módulo.
bool puedeConsultarPrestamos(
  TicketProvider sale,
  SesionState sesion,
  Customer? cliente,
) =>
    !sale.isQuotation &&
    sesion.config?.permitirRetornoEnvase == true &&
    sesion.config?.inventario == true &&
    clienteRegistradoParaEnvase(cliente, sesion) &&
    (sesion.hasPermission('INVENTARIO_VER') ||
        sesion.hasPermission('SUPER_USUARIO'));

ModoEnvase modoEnvase(TicketDetail td) => td.prestamoEnvase == true
    ? ModoEnvase.prestamo
    : td.devolvioEnvase == true
    ? ModoEnvase.canje
    : ModoEnvase.venta;

String etiquetaModoEnvase(ModoEnvase modo) => switch (modo) {
  ModoEnvase.canje => 'Canje',
  ModoEnvase.venta => 'Venta con envase',
  ModoEnvase.prestamo => 'Préstamo',
};

String detalleModoEnvase(ModoEnvase modo) => switch (modo) {
  ModoEnvase.canje => 'El cliente entrega un envase vacío.',
  ModoEnvase.venta => 'El cliente compra también el envase.',
  ModoEnvase.prestamo => 'El cliente devolverá el envase después.',
};

String resumenEnvase(TicketDetail td) {
  final cantidad = (td.cantidad ?? 0);
  final n = cantidad == cantidad.roundToDouble()
      ? cantidad.toInt().toString()
      : cantidad.toString();
  final uno = cantidad == 1;
  return switch (modoEnvase(td)) {
    ModoEnvase.canje =>
      '${uno ? 'Ingresa' : 'Ingresan'} $n ${uno ? 'vacío' : 'vacíos'} al entregar.',
    ModoEnvase.prestamo =>
      '$n ${uno ? 'envase por devolver' : 'envases por devolver'}.',
    ModoEnvase.venta => 'El precio incluye el envase.',
  };
}

/// Tarifa automática. En productos con envase configurado: canje/préstamo usan
/// el precio "para canje" (sede y mayoreo por cantidad) y la venta con envase
/// el precio normal sin las tarifas de canje. Mismo IGV y recargo que el normal.
double getAutomaticPrice(
  Product product,
  SesionState sesion,
  double qty, {
  required bool conCanje,
}) {
  final office = sesion.office!;
  final ops = {
    'comercial': sesion.comercial, 'qty': qty,
    'igv': sesion.config!.igv,
    'porcentajeRecargoPorItem': sesion.config!.porcentajeRecargoPorItem,
  };
  if (!productoConEnvase(product, sesion)) {
    return getPriceProduct(product, office, ops);
  }
  final contenido = conCanje ? tarifaContenidoEnvase(product, sesion, qty) : null;
  if (contenido != null) {
    return getPriceProduct(
      product.copyWith(preciosPorPuntoVenta: false, preciosVenta: [
        ProductPrice(tipoPrecio: 'POR_DEFECTO', precio: contenido.precio),
      ]),
      office,
      {...ops, 'comercial': null},
    );
  }
  return getPriceProduct(
    product.copyWith(
      preciosVenta: (product.preciosVenta ?? []).where((p) => p.paraCanje != true).toList(),
    ),
    office,
    ops,
  );
}

/// Tarifa de contenido aplicable en la sede y a esta cantidad.
ProductPrice? tarifaContenidoEnvase(Product product, SesionState sesion, double cantidad) {
  if (!productoConEnvase(product, sesion)) return null;
  final porSede = product.preciosPorPuntoVenta == true;
  final elegibles = (product.preciosVenta ?? []).where((p) =>
    p.paraCanje == true && p.precio != null && p.estado != false && p.eliminado != true &&
    p.canalVentaId == null &&
    (porSede ? p.puntoVenta?.id == sesion.office?.id : p.puntoVenta == null) &&
    (p.tipoPrecio != 'MAYOREO' || ((p.unidadesMayoreo ?? 0) > 0 && p.unidadesMayoreo! <= cantidad))
  ).toList();
  final mayoreo = elegibles.where((p) => p.tipoPrecio == 'MAYOREO').toList()
    ..sort((a, b) => b.unidadesMayoreo!.compareTo(a.unidadesMayoreo!));
  return mayoreo.firstOrNull ?? elegibles.firstOrNull;
}

SesionState sesionParaLinea(TicketDetail linea,SesionState sesion) {
  if(sesion.comercial?.activo!=true)return sesion;
  return sesion.copyWith(comercial:sesion.comercial!.conCabecera(linea.tipoPrecioInicialId ?? linea.tipoComercialId));
}
