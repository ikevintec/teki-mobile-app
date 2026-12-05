import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teki_app/src/data/datasource/remote_dashboard.dart';
import 'package:teki_app/src/data/models/response/total_utilidad.dart';

class _Adapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  final Map<String, Object> respuestas;
  _Adapter(this.respuestas);

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream,
      Future<void>? cancelFuture) async {
    requests.add(options);
    return ResponseBody.fromString(jsonEncode(respuestas[options.path]), 200, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test('ventas de hoy: montos del backend con notas y conteo solo de F/B/NV, canal plataforma', () async {
    final adapter = _Adapter({
      '/tickets/operations/totales': [
        {
          'codigoMoneda': 'PEN',
          'totalFacturas': 100,
          'totalBoletas': 50,
          'totalNotasVenta': 10,
          'totalNotasDebito': 5,
          'totalNotasCredito': 20,
        },
        {'totalFacturas': 1},
      ],
      '/tickets': {'totalElements': 7},
    });
    final remote = RemoteDashboardDatasource(dio: Dio()..httpClientAdapter = adapter);

    final r = await remote.getTodaySalesSummary({'idPuntoVenta': '2'});

    expect(r.totalVentas, 7);
    expect(r.montos.single.moneda, 'PEN');
    expect(r.montos.single.monto, 145);
    for (final req in adapter.requests) {
      expect(req.queryParameters['filtroCanal'], 'PLATFORM');
      expect(req.queryParameters['idPuntoVenta'], '2');
    }
    final conteo = adapter.requests.firstWhere((r) => r.path == '/tickets');
    expect(conteo.queryParameters['filtroTipoComprobante'], ['01', '03', 'NV']);
    expect(conteo.queryParameters['perPage'], '1');
  });

  test('totales de utilidad descarta filas sin moneda', () async {
    final adapter = _Adapter({
      '/tickets/operations/totales-utilidad': [
        {'codigoMoneda': 'PEN', 'totalVentas': 100, 'totalCompras': 60, 'lineas': 3, 'lineasSinCosto': 0},
        {'totalVentas': 1},
      ],
    });
    final remote = RemoteDashboardDatasource(dio: Dio()..httpClientAdapter = adapter);
    final r = await remote.getTotalesUtilidad({});
    expect(r.single.codigoMoneda, 'PEN');
    expect(adapter.requests.single.queryParameters['filtroCanal'], 'PLATFORM');
  });

  group('resumen de utilidad como la web', () {
    test('completa: ventas menos costo y margen sobre ventas', () {
      final r = const TotalUtilidad(
              codigoMoneda: 'PEN', totalVentas: 100, totalCompras: 60, lineas: 3, lineasSinCosto: 0)
          .resumir();
      expect(r.completa, isTrue);
      expect(r.utilidad, 40);
      expect(r.margen, 40);
    });

    test('con líneas sin costo: solo la utilidad de lo costeado', () {
      final r = const TotalUtilidad(
        codigoMoneda: 'PEN',
        totalVentas: 100,
        totalCompras: 30,
        ventasConCosto: 50,
        comprasConCosto: 30,
        lineas: 4,
        lineasSinCosto: 2,
      ).resumir();
      expect(r.completa, isFalse);
      expect(r.utilidad, 20);
      expect(r.base, 50);
      expect(r.margen, 40);
    });

    test('costo pendiente sin conteo: no hay utilidad que afirmar', () {
      final r = const TotalUtilidad(codigoMoneda: 'PEN', totalVentas: 100, totalCompras: 30, costoPendiente: true)
          .resumir();
      expect(r.completa, isFalse);
      expect(r.utilidad, isNull);
      expect(r.lineasSinCosto, isNull);
    });
  });
}
