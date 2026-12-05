import 'package:teki_app/src/utils/network_error.dart';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:teki_app/src/data/models/teki_model/currency.dart';
import 'package:teki_app/src/data/models/teki_model/product.dart';
import 'package:teki_app/src/data/models/teki_model/product_image.dart';
import 'package:teki_app/src/data/models/response/products.dart';
import 'package:teki_app/src/domain/datasource/products_datasource.dart';
import 'package:teki_app/src/utils/api_client.constant.dart';
import 'package:teki_app/src/utils/notifications.dart';

class RemoteProducts extends ProductsDatasource {
  Dio dio = ApiClient.dio;
  @override
  Future<Product> getProductById(int id) async {
    try {
      final response = await dio.get('/products/$id');
      return Product.fromJson(response.data);
    } on DioException catch (e) {
      if (e.message == 'SESSION_EXPIRED') {
        throw Exception('Sesión expirada');
      }
      if (e.response == null) {
        errorNotification((e.message ?? NetworkMessages.unreachable));
        return Future.error((e.message ?? NetworkMessages.unreachable));
      }
      final resData = e.response?.data;
      final errorMessage = (resData is Map ? (resData['mensaje'] ?? resData['message']) : null) ?? e.message ?? 'Error de conexión';
      return Future.error(errorMessage);
    } catch (e) {
      return Future.error(e.toString());
    }
  }

  @override
  Future<ProductResponse> getProducts(Map<String, dynamic> params) async {
    try {
      final response = await dio.get('/products', queryParameters: params);
      return ProductResponse.fromJson(response.data);
    } on DioException catch (e) {
      if (e.message == 'SESSION_EXPIRED') {
        throw Exception('Sesión expirada');
      }
      if (e.response == null) {
        errorNotification((e.message ?? NetworkMessages.unreachable));
        return Future.error((e.message ?? NetworkMessages.unreachable));
      }
      final resData = e.response?.data;
      final errorMessage = (resData is Map ? (resData['mensaje'] ?? resData['message']) : null) ?? e.message ?? 'Error de conexión';
      errorNotification(errorMessage);

      return ProductResponse(
        content: [],
        empty: true,
        first: true,
        last: false,
        number: 0,
        pageable: null,
        size: 0,
        sort: null,
        totalElements: 0,
        totalPages: 0,
      );
    } catch (e) {
      errorNotification(e.toString());
      return ProductResponse(
        content: [],
        empty: true,
        first: true,
        last: false,
        number: 0,
        pageable: null,
        size: 0,
        sort: null,
        totalElements: 0,
        totalPages: 0,
      );
    }
  }

  @override
  Future<List<Product>> searchProducts(Map<String, dynamic> params) async {
    try {
      final response = await dio.get('/products/search', queryParameters: params);
      return (response.data as List)
          .map((product) => Product.fromJson(product))
          .toList();
    } on DioException catch (e) {
      if (e.message == 'SESSION_EXPIRED') {
        throw Exception('Sesión expirada');
      }
      if (e.response == null) {
        errorNotification((e.message ?? NetworkMessages.unreachable));
        return Future.error((e.message ?? NetworkMessages.unreachable));
      }
      final resData = e.response?.data;
      final errorMessage = (resData is Map ? (resData['mensaje'] ?? resData['message']) : null) ?? e.message ?? 'Error de conexión';
      errorNotification(errorMessage);
      return [];
    } catch (e) {
      errorNotification(e.toString());
      return [];
    }
  }

  /// Todos los productos sin paginación, para la búsqueda local. Devuelve el
  /// JSON crudo: son 4-5MB que se guardan tal cual en disco y se parsean después
  /// en un isolate, sin tocar el hilo principal.
  @override
  Future<String> getFlatProductsRaw() async {
    try {
      final response = await dio.get<String>(
        '/products/flat',
        queryParameters: {'paginacion': false},
        options: Options(responseType: ResponseType.plain),
      );
      return response.data ?? '[]';
    } on DioException catch (e) {
      if (e.message == 'SESSION_EXPIRED') {
        throw Exception('Sesión expirada');
      }
      if (e.response == null) {
        return Future.error((e.message ?? NetworkMessages.unreachable));
      }
      // Con ResponseType.plain el cuerpo del error también llega como String.
      final resData = _decodeIfJson(e.response?.data);
      final errorMessage = (resData is Map ? (resData['mensaje'] ?? resData['message']) : null) ?? e.message ?? 'Error de conexión';
      return Future.error(errorMessage);
    } catch (e) {
      return Future.error(e.toString());
    }
  }

  /// Imágenes por lote (`/products/operations/images/by-product-ids`) para
  /// enriquecer resultados de la búsqueda ligera o del cache local, que no las
  /// traen. Best-effort: ante un error devuelve vacío y las cards muestran el
  /// placeholder.
  @override
  Future<Map<int, List<ProductImage>>> getImagesByProductIds(
      List<int> productIds) async {
    final ids = productIds.toSet().toList();
    if (ids.isEmpty) return {};
    try {
      final response = await dio.post(
        '/products/operations/images/by-product-ids',
        data: ids,
        options: Options(contentType: Headers.jsonContentType),
      );
      final data = response.data;
      final list = data is List ? data : const [];
      final result = <int, List<ProductImage>>{};
      for (final item in list) {
        if (item is! Map) continue;
        final id = item['id'];
        final imagenes = item['imagenes'];
        if (id is! int || imagenes is! List) continue;
        result[id] = [
          for (final img in imagenes)
            if (img is Map)
              ProductImage.fromJson(Map<String, dynamic>.from(img)),
        ];
      }
      return result;
    } catch (_) {
      return {};
    }
  }

  dynamic _decodeIfJson(dynamic data) {
    if (data is! String) return data;
    try {
      return jsonDecode(data);
    } catch (_) {
      return data;
    }
  }

  @override
  Future<List<Product>> getProductsByBrand(String brand) {
    // TODO: implement getProductsByBrand
    throw UnimplementedError();
  }

  @override
  Future<List<Product>> getProductsByCategory(String category) {
    // TODO: implement getProductsByCategory
    throw UnimplementedError();
  }

  @override
  Future<List<Currency>> getCurrency() async {
    try {
      final response = await dio.get('/currencies');
      List<Currency> currencies = (response.data as List)
          .map((currency) => Currency.fromJson(currency))
          .toList();
      return currencies;
    } on DioException catch (e) {
      if (e.message == 'SESSION_EXPIRED') {
        throw Exception('Sesión expirada');
      }
      return Future.error(e.toString());
    } catch (e) {
      return Future.error(e.toString());
    }
  }

  @override
  Future<Product> createProduct(Product product) async {
    try {
      final response = await dio.post('/products', data: product.toJson());
      return Product.fromJson(response.data);
    } on DioException catch (e) {
      if (e.message == 'SESSION_EXPIRED') {
        throw Exception('Sesión expirada');
      }
      return Future.error(e.toString());
    } catch (e) {
      return Future.error(e.toString());
    }
  }

  @override
  Future<Product> updateProduct(Product product) async {
    try {
      // El flag igv ya no se edita: sin él, el backend conserva el del producto y toma la afectación enviada.
      final response = await dio.put('/products', data: product.toJson()..remove('igv'));
      return Product.fromJson(response.data);
    } on DioException catch (e) {
      if (e.message == 'SESSION_EXPIRED') {
        throw Exception('Sesión expirada');
      }
      return Future.error(e.toString());
    } catch (e) {
      return Future.error(e.toString());
    }
  }

  /// El PUT de /products no borra precios comerciales ausentes: su baja va por este endpoint.
  @override
  Future<void> deleteProductPrice(int id) async {
    try {
      await dio.delete('/product-prices/$id');
    } on DioException catch (e) {
      if (e.message == 'SESSION_EXPIRED') {
        throw Exception('Sesión expirada');
      }
      final resData = e.response?.data;
      final mensaje = (resData is Map ? (resData['mensaje'] ?? resData['message']) : null) ??
          e.message ??
          NetworkMessages.unreachable;
      errorNotification('No se pudo eliminar el precio: $mensaje');
      return Future.error(mensaje);
    }
  }
}
