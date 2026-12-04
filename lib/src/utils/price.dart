import 'package:teki_app/src/domain/distribuidor/contexto_comercial.dart';
import 'package:flutter/foundation.dart';
import 'package:teki_app/src/data/models/teki_model/office.dart';
import 'package:teki_app/src/data/models/teki_model/product.dart';
import 'package:teki_app/src/data/models/teki_model/product_price.dart';

/// Representación monetaria del catálogo anterior. La afectación fiscal se calcula en la línea.
bool conviertePrecioRegistrado(Product product) => product.igv != true;

/// Cobro de referencia de factura/boleta; separa la representación anterior del impuesto de la línea.
double precioCobroCatalogo(Product product, double precio, {double igv = 0.18,
    bool incluyeIgv = true, bool retornoEnvase = false, Office? office}) {
  final factor = 1 + igv;
  final convertido = precio * (conviertePrecioRegistrado(product) ? factor : 1);
  if (incluyeIgv) return convertido;
  final envase = retornoEnvase && product.envaseRetornable == true && product.productoEnvase?.id != null;
  final valor = envase || conviertePrecioRegistrado(product) ? convertido / factor : convertido;
  final afectacion = (office?.codigoAfectacionPorDefecto?.isNotEmpty ?? false)
      ? office!.codigoAfectacionPorDefecto : product.tipoAfectacion;
  return esGravado(afectacion) ? valor * factor : valor;
}

/// Gravado oneroso ('10'); vacío o nulo cuenta como gravado, como en la web.
bool esGravado(String? afectacion) =>
    afectacion == null || afectacion.isEmpty || afectacion == '10';

/// Separa el recargo incluido en la tarifa para incorporarlo una sola vez en otros cargos.
double precioSinRecargoPorItem(double precio, double igv, double porcentajeRecargo) =>
    precio / (1 + igv + porcentajeRecargo / 100) * (1 + igv);

double getPriceProduct(Product product, Office puntoVenta, Map<String, dynamic>? ops) {
    ops ??= {};
    final contexto = ops['comercial'] as ContextoComercial?;
    if (contexto?.activo == true) {
      final elegido = contexto!.elegir(product, puntoVenta.id, (ops['qty'] as num?)?.toDouble() ?? 1);
      if(elegido?.precio == null) throw StateError('No hay precio comercial. Selecciona un precio o ingresa uno autorizado.');
      final igv = (ops['igv'] as num?)?.toDouble() ?? 0;
      var precio = elegido!.precio! * (conviertePrecioRegistrado(product) ? 1 + igv : 1);
      if(ops.containsKey('porcentajeRecargoPorItem') && ops['absolute'] != true) {
        precio = precioSinRecargoPorItem(precio, igv, (ops['porcentajeRecargoPorItem'] as num?)?.toDouble() ?? 0);
      }
      return precio;
    }
    if (product.preciosVenta == null || product.preciosVenta!.isEmpty) {
      return 0;
    } else {
      final listPrices = product.preciosVenta!.where((pv) => pv.tipoComercialId == null && pv.estado != false && pv.eliminado != true && (
          (product.preciosPorPuntoVenta == true &&
              pv.puntoVenta != null &&
              pv.puntoVenta!.id == puntoVenta.id) ||
          (product.preciosPorPuntoVenta != true && pv.puntoVenta == null))).toList();

      final double igv = (ops['igv'] ?? 0).toDouble();

      // Mayoreo
      if (ops.containsKey('qty')) {
        final wholesalePrice = _wholesale(listPrices, ops['qty']);
        if (wholesalePrice != null) {
          double price = wholesalePrice.precio ?? 0;
          if (conviertePrecioRegistrado(product)) {
            price *= (1 + igv);
          }
          // Apply the same porcentajeRecargoPorItem adjustment as the default price
          // so the recargo is handled globally (otrosCargos) and not double-counted.
          if (ops.containsKey('porcentajeRecargoPorItem') && !(ops['absolute'] ?? false)) {
            final double porcentajeRecargo = (ops['porcentajeRecargoPorItem'] ?? 0).toDouble();
            price = precioSinRecargoPorItem(price, igv, porcentajeRecargo);
          }
          return price;
        }
      }

      // Default
      final defaultPriceObj =
          listPrices.firstWhere((pv) => pv.tipoPrecio == 'POR_DEFECTO', orElse: () => ProductPrice(precio: 0, tipoPrecio: 'POR_DEFECTO'));
      double defaultPrice = defaultPriceObj.precio ?? 0;

      if (conviertePrecioRegistrado(product)) {
        defaultPrice *= (1 + igv);
      }

      if (ops.containsKey('porcentajeRecargoPorItem') && !(ops['absolute'] ?? false)) {
        final double porcentajeRecargo = (ops['porcentajeRecargoPorItem'] ?? 0).toDouble();
        defaultPrice = precioSinRecargoPorItem(defaultPrice, igv, porcentajeRecargo);
        debugPrint('Precio tiene recargo en el producto: $defaultPrice');
      }

      return defaultPrice;
    }
  }

  ProductPrice? _wholesale(List<ProductPrice> arr, double target) {
    // Paridad con la web (util-functions.ts wholesale): solo precios de tipo
    // MAYOREO y ORDENADOS por unidadesMayoreo — la búsqueda binaria de abajo
    // exige orden ascendente; sin él puede devolver el tramo equivocado.
    arr = arr
        .where((pv) =>
            pv.tipoPrecio == 'MAYOREO' && (pv.unidadesMayoreo ?? 0) > 0)
        .toList()
      ..sort((a, b) => a.unidadesMayoreo!.compareTo(b.unidadesMayoreo!));
    int start = 0;
    int end = arr.length - 1;
    int ans = -1;

    while (start <= end) {
      int mid = (start + end) ~/ 2;
      if (arr[mid].unidadesMayoreo! > target) {
        end = mid - 1;
      } else {
        ans = mid;
        start = mid + 1;
      }
    }

    return ans >= 0 ? arr[ans] : null;
  }
