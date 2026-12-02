import 'package:dio/dio.dart';
import 'package:teki_app/src/data/models/response/daily_sales_summary.dart';
import 'package:teki_app/src/data/models/response/dashboard_analytics.dart';
import 'package:teki_app/src/data/models/response/top_product.dart';
import 'package:teki_app/src/data/models/response/total_utilidad.dart';
import 'package:teki_app/src/data/models/teki_model/total_counter.dart';
import 'package:teki_app/src/domain/datasource/dashboard_datasource.dart';
import 'package:teki_app/src/utils/api_client.constant.dart';

class RemoteDashboardDatasource implements DashboardDatasource {
  final Dio dio;

  RemoteDashboardDatasource({Dio? dio}) : dio = dio ?? ApiClient.dio;

  @override
  Future<TotalCounter> getSalesCount(int idPuntoVenta) async {
    try {
      final response = await dio.get('/tickets', queryParameters: {
        'pageNumber': '0',
        'perPage': '1',
        'filtroEstadoAnulacion': 'false',
        'sortOrder': '1',
        'sortField': 'fechaEmision',
        'idPuntoVenta': idPuntoVenta.toString(),
      });

      return TotalCounter.fromJson(response.data);
    } on DioException catch (e) {
      if (e.message == 'SESSION_EXPIRED') {
        throw Exception('Sesión expirada');
      }
      if (e.response == null) rethrow;
      final resData = e.response?.data;
      final message = (resData is Map ? (resData['mensaje'] ?? resData['message']) : null) ?? e.message ?? 'Error de conexión';
      return Future.error('❌ Ventas: $message');
    } catch (e) {
      return Future.error('❌ Ventas: ${e.toString()}');
    }
  }

  @override
  Future<TotalCounter> getCustomerCount() async {
    try {
      final response = await dio.get('/customers', queryParameters: {
        'paginacion': 'true',
        'pageNumber': '0',
        'perPage': '1',
      });

      return TotalCounter.fromJson(response.data);
    } on DioException catch (e) {
      if (e.message == 'SESSION_EXPIRED') {
        throw Exception('Sesión expirada');
      }
      if (e.response == null) rethrow;
      final resData = e.response?.data;
      final message = (resData is Map ? (resData['mensaje'] ?? resData['message']) : null) ?? e.message ?? 'Error de conexión';
      return Future.error('❌ Clientes: $message');
    } catch (e) {
      return Future.error('❌ Clientes: ${e.toString()}');
    }
  }

  /// ✅ Nuevo método: obtiene montos agrupados por moneda desde los tickets
  // Future<List<Map<String, dynamic>>> getAmountsByCurrency(
  //     Map<String, dynamic> params) async {
  //   try {
  //     final response = await dio.get('/tickets/list', queryParameters: params);

  //     final List<dynamic> tickets = response.data;

  //     if (tickets.isEmpty) {
  //       return [
  //         {'monto': 0, 'codigoMoneda': 'PEN'}
  //       ];
  //     }

  //     // Agrupar por 'codigoMoneda'
  //     final Map<String, List<Map<String, dynamic>>> grouped = {};
  //     for (var ticket in tickets) {
  //       final t = Map<String, dynamic>.from(ticket);
  //       final key = t['codigoMoneda'];
  //       grouped.putIfAbsent(key, () => []).add(t);
  //     }

  //     // Reducir por moneda
  //     final List<Map<String, dynamic>> result = [];
  //     grouped.forEach((moneda, items) {
  //       final montoTotal = items.fold<double>(0, (sum, t) {
  //         final total = (t['totalVenta'] ?? 0).toDouble();
  //         final tipo = t['tipoComprobante']?.toString();
  //         return sum + (tipo == '07' ? -total : total);
  //       });
  //       result.add({'monto': montoTotal, 'codigoMoneda': moneda});
  //     });

  //     return result;
  //   } on DioException catch (e) {
  //     final message =
  //         e.response?.data['message'] ?? e.message ?? 'Error al obtener montos';
  //     return Future.error('❌ Montos por moneda: $message');
  //   } catch (e) {
  //     return Future.error('❌ Montos por moneda: ${e.toString()}');
  //   }
  // }

  Future<List<Map<String, dynamic>>> getAmountsByCurrency(
      Map<String, dynamic> params) async {
    try {
      final response = await dio.get('/tickets', queryParameters: params);

      final List<dynamic> tickets = response.data;

      if (tickets.isEmpty) {
        return [
          {'monto': 0.0, 'codigoMoneda': 'PEN'}
        ];
      }

      // Agrupar por código de moneda
      final Map<String, List<Map<String, dynamic>>> grouped = {};

      for (var ticket in tickets) {
        final t = Map<String, dynamic>.from(ticket);
        final key = t['codigoMoneda'] ?? 'PEN';
        grouped.putIfAbsent(key, () => []).add(t);
      }

      // Reducir por moneda
      final List<Map<String, dynamic>> result = [];

      grouped.forEach((moneda, items) {
        final double montoTotal = items.fold(0.0, (sum, t) {
          final double total = (t['totalVenta'] ?? 0).toDouble();
          final String tipo = (t['tipoComprobante'] ?? '').toString();
          return sum + (tipo == '07' ? -total : total);
        });

        result.add({'monto': montoTotal, 'codigoMoneda': moneda});
      });

      return result;
    } on DioException catch (e) {
      if (e.message == 'SESSION_EXPIRED') {
        throw Exception('Sesión expirada');
      }
      if (e.response == null) rethrow;
      final resData = e.response?.data;
      final message = (resData is Map ? (resData['mensaje'] ?? resData['message']) : null) ?? e.message ?? 'Error al obtener montos';
      return Future.error('❌ Montos por moneda: $message');
    } catch (e) {
      return Future.error('❌ Montos por moneda: ${e.toString()}');
    }
  }

  @override
  Future<DailySalesSummary> getTodaySalesSummary(
      Map<String, dynamic> params) async {
    try {
      // Como el reporte de ventas de la web: canal plataforma, montos por moneda
      // calculados en el backend (F + B + NV + ND − NC) y solo F/B/NV cuentan como venta.
      final filtros = {...params, 'filtroCanal': 'PLATFORM'};
      final respuestas = await Future.wait([
        dio.get('/tickets/operations/totales', queryParameters: filtros),
        dio.get('/tickets', queryParameters: {
          ...filtros,
          'filtroTipoComprobante': const ['01', '03', 'NV'],
          'pageNumber': '0',
          'perPage': '1',
        }),
      ]);
      final montos = <MontoMonedaVenta>[];
      for (final fila in respuestas[0].data as List) {
        final t = Map<String, dynamic>.from(fila as Map);
        final moneda = t['codigoMoneda'] as String?;
        if (moneda == null) continue;
        double v(String k) => ((t[k] ?? 0) as num).toDouble();
        montos.add(MontoMonedaVenta(
          moneda: moneda,
          monto: v('totalFacturas') +
              v('totalBoletas') +
              v('totalNotasVenta') +
              v('totalNotasDebito') -
              v('totalNotasCredito'),
        ));
      }
      if (montos.isEmpty) montos.add(const MontoMonedaVenta(moneda: 'PEN', monto: 0));
      final conteo = TotalCounter.fromJson(
          Map<String, dynamic>.from(respuestas[1].data as Map));
      return DailySalesSummary(totalVentas: conteo.total, montos: montos);
    } on DioException catch (e) {
      if (e.message == 'SESSION_EXPIRED') throw Exception('Sesión expirada');
      if (e.response == null) rethrow;
      final resData = e.response?.data;
      final message = (resData is Map ? (resData['mensaje'] ?? resData['message']) : null) ?? e.message ?? 'Error de conexión';
      return Future.error('❌ Ventas del día: $message');
    } catch (e) {
      return Future.error('❌ Ventas del día: ${e.toString()}');
    }
  }

  @override
  Future<List<TopProduct>> getTopProducts(Map<String, dynamic> params) async {
    try {
      // Misma ruta que la web (product.service.ts findTopOrders); sin el
      // segmento /operations el backend hace match con GET /products/{id}.
      final response = await dio.get('/products/operations/top-orders', queryParameters: params);
      return (response.data as List)
          .map((e) => TopProduct.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      if (e.message == 'SESSION_EXPIRED') throw Exception('Sesión expirada');
      if (e.response == null) rethrow;
      final resData = e.response?.data;
      final message = (resData is Map ? (resData['mensaje'] ?? resData['message']) : null) ?? e.message ?? 'Error de conexión';
      return Future.error('❌ Top productos: $message');
    } catch (e) {
      return Future.error('❌ Top productos: ${e.toString()}');
    }
  }

  /// GET genérico para listas de analíticas: aplica el mismo manejo de
  /// errores de todo el datasource y mapea cada elemento con [fromJson].
  Future<List<T>> _getAnalyticsList<T>(
    String path,
    Map<String, dynamic> params,
    T Function(Map<String, dynamic>) fromJson, {
    required String label,
    bool paginated = false,
  }) async {
    try {
      final response = await dio.get(path, queryParameters: params);
      final data =
          paginated ? (response.data['content'] as List? ?? []) : (response.data as List);
      return data.map((e) => fromJson(e as Map<String, dynamic>)).toList();
    } on DioException catch (e) {
      if (e.message == 'SESSION_EXPIRED') throw Exception('Sesión expirada');
      if (e.response == null) rethrow;
      final resData = e.response?.data;
      final message = (resData is Map ? (resData['mensaje'] ?? resData['message']) : null) ?? e.message ?? 'Error de conexión';
      return Future.error('❌ $label: $message');
    } catch (e) {
      return Future.error('❌ $label: ${e.toString()}');
    }
  }

  @override
  Future<List<TotalCategory>> getTotalCategories(Map<String, dynamic> params) =>
      _getAnalyticsList('/total-categories', params, TotalCategory.fromJson,
          label: 'Ventas por categoría');

  @override
  Future<List<ScheduleSale>> getSalesBySchedule(Map<String, dynamic> params) =>
      _getAnalyticsList('/sales-by-schedule', params, ScheduleSale.fromJson,
          label: 'Ventas por horario');

  @override
  Future<List<VendorSummary>> getVendorsSummary(Map<String, dynamic> params) =>
      _getAnalyticsList('/summary-vendedores', params, VendorSummary.fromJson,
          label: 'Ventas por vendedor', paginated: true);

  @override
  Future<List<TotalUtilidad>> getTotalesUtilidad(
      Map<String, dynamic> params) async {
    try {
      final response = await dio.get('/tickets/operations/totales-utilidad',
          queryParameters: {...params, 'filtroCanal': 'PLATFORM'});
      return (response.data as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .where((e) => e['codigoMoneda'] != null)
          .map(TotalUtilidad.fromJson)
          .toList();
    } on DioException catch (e) {
      if (e.message == 'SESSION_EXPIRED') throw Exception('Sesión expirada');
      if (e.response == null) rethrow;
      final resData = e.response?.data;
      final message = (resData is Map ? (resData['mensaje'] ?? resData['message']) : null) ?? e.message ?? 'Error de conexión';
      return Future.error('❌ Utilidad: $message');
    }
  }
}
