import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';

class AccountsReceivableNameAdapter implements HttpClientAdapter {
  AccountsReceivableNameAdapter({this.tipoCuenta = 'CC'});
  final String tipoCuenta;
  final requests = <RequestOptions>[];
  Map<String, dynamic> get account => {
    'id': 71,
    'tipoCuenta': tipoCuenta,
    'estadoCredito': 'PENDIENTE',
    'serie': 'N001',
    'numero': 71,
    'comprobante': tipoCuenta == 'CP' ? 'F001-71' : null,
    'denominacionReceptor': 'Ana crédito de prueba',
    'cliente': {'id': 10, 'razonSocial': 'Clientes varios', 'porDefecto': true},
    'nombreProveedor': 'Proveedor de prueba',
    'codigoMoneda': 'PEN',
    'totalVenta': 100.0,
    'totalVentaCredito': 100.0,
    'totalCompra': 100.0,
    'montoPagado': 0.0,
    'montoRestante': 100.0,
  };
  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? stream,
    Future<void>? cancel,
  ) async {
    requests.add(o);
    if (o.method != 'GET') {
      throw StateError('No se permiten escrituras en esta fixture');
    }
    final Object data = switch (o.path) {
      '/accounts-receivable' => {
        'content': [account],
      },
      '/accounts-receivable/71' => account,
      '/accounts-receivable-detail' => <Object>[],
      '/accounts-receivable/operations/totales' => {
        'codigoMoneda': 'PEN',
        'totalCredito': 100.0,
        'totalPagado': 0.0,
      },
      '/currencies' => [
        {'codigoMoneda': 'PEN', 'tipoCambio': 1.0},
      ],
      _ => throw StateError('HTTP no previsto: ${o.path}'),
    };
    return ResponseBody.fromString(
      jsonEncode(data),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
