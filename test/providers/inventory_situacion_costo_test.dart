import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teki_app/src/data/models/response/inventory_response.dart';
import 'package:teki_app/src/data/models/teki_model/inventory.dart';
import 'package:teki_app/src/data/models/teki_model/valor_inventario.dart';
import 'package:teki_app/src/domain/repositories/inventory_repository.dart';
import 'package:teki_app/src/domain/repositories/inventory_valor_repository.dart';
import 'package:teki_app/src/providers/config/config.dart';
import 'package:teki_app/src/providers/inventory/inventory_provider.dart';
import 'package:teki_app/src/providers/inventory/inventory_valor_provider.dart';

import '../support/loyalty_fixture.dart';

class _Repository implements InventoryRepository {
  final calls = <Map<String, dynamic>>[];
  @override
  Future<InventoryResponse> getInventory(Map<String, dynamic> params) async {
    calls.add(Map.of(params));
    return InventoryResponse(
      content: [Inventory(id: calls.length)],
      empty: false,
      first: true,
      last: true,
      number: 0,
      size: 1,
      totalElements: 1,
      totalPages: 1,
      sort: null,
      pageable: null,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ValorRepository implements InventoryValorRepository {
  final calls = <Map<String, dynamic>>[];
  final revisar = <Map<String, dynamic>>[];
  ValorInventario? valor = const ValorInventario(valorTotal: 50);
  @override
  Future<ValorInventario?> getValor(Map<String, dynamic> params) async {
    calls.add(params);
    return valor;
  }

  @override
  Future<List<CostoPorRevisar>> getCostosPorRevisar(Map<String, dynamic> params) async {
    revisar.add(params);
    return const [CostoPorRevisar(nombre: 'X')];
  }
}

void main() {
  test('la situación de costo viaja a la lista y excluye el filtro de stock', () async {
    final repo = _Repository();
    final notifier = InventoryNotifier(inventoryRepository: repo);
    addTearDown(notifier.dispose);
    await notifier.loadInventory(1, search: 'arroz');
    await notifier.setStockFilter(InventoryStockFilter.agotado);
    await notifier.setSituacionCosto(SituacionCostoInventario.stockNegativo);
    expect(repo.calls.last['situacionCosto'], 'STOCK_NEGATIVO');
    expect(repo.calls.last.containsKey('limiteStock'), isFalse);
    expect(repo.calls.last['clave'], 'arroz');
    expect(notifier.state.stockFilter, InventoryStockFilter.todos);

    // Buscar conserva la situación; elegir un filtro de stock la quita.
    await notifier.searchInventory('azucar');
    expect(repo.calls.last['situacionCosto'], 'STOCK_NEGATIVO');
    await notifier.setStockFilter(InventoryStockFilter.bajo);
    expect(repo.calls.last.containsKey('situacionCosto'), isFalse);
    expect(notifier.state.situacionCosto, isNull);
  });

  test('tocar la situación activa la quita, y otra oficina la descarta', () async {
    final repo = _Repository();
    final notifier = InventoryNotifier(inventoryRepository: repo);
    addTearDown(notifier.dispose);
    await notifier.loadInventory(1);
    await notifier.setSituacionCosto(SituacionCostoInventario.sinCosto);
    await notifier.setSituacionCosto(SituacionCostoInventario.sinCosto);
    expect(notifier.state.situacionCosto, isNull);
    expect(repo.calls.last.containsKey('situacionCosto'), isFalse);

    await notifier.setSituacionCosto(SituacionCostoInventario.sinCosto);
    await notifier.loadInventory(2);
    expect(notifier.state.situacionCosto, isNull);

    // «Todos» también quita la situación aunque el filtro de stock ya sea todos.
    await notifier.setSituacionCosto(SituacionCostoInventario.sinCosto);
    await notifier.setStockFilter(InventoryStockFilter.todos);
    expect(notifier.state.situacionCosto, isNull);

    final llamadas = repo.calls.length;
    await notifier.setSituacionCosto(null);
    expect(repo.calls.length, llamadas, reason: 'sin situación no recarga');
  });

  test('el valor usa punto de venta, búsqueda y límite, sin conStock ni situación', () async {
    final repo = _ValorRepository();
    final notifier = InventoryValorNotifier(repository: repo);
    addTearDown(notifier.dispose);
    await notifier.load(7, clave: 'arroz', stockFilter: InventoryStockFilter.bajo);
    expect(repo.calls.single, {'idPuntoVenta': 7, 'clave': 'arroz', 'limiteStock': 'STOCK_MINIMO'});
    expect(notifier.state.valor?.valorTotal, 50);

    await notifier.load(7, clave: 'arroz', stockFilter: InventoryStockFilter.bajo);
    expect(repo.calls.length, 1, reason: 'mismos filtros no repiten la consulta');
    await notifier.load(7, clave: 'arroz', stockFilter: InventoryStockFilter.bajo, forzar: true);
    expect(repo.calls.length, 2);

    final costos = await notifier.costosPorRevisar();
    expect(costos.single.nombre, 'X');
    expect(repo.revisar.single, repo.calls.last);

    repo.valor = null; // backend sin endpoint o con error
    await notifier.load(7, stockFilter: InventoryStockFilter.agotado);
    expect(repo.calls.last['limiteStock'], 'STOCK_AGOTADO');
    expect(notifier.state.valor, isNull);
  });

  // Regresión QA: la pestaña Inventario del dashboard no tenía el cableado de la
  // pantalla; el provider debe pedir el valor por sí mismo al seguir la lista.
  ProviderContainer contenedor(_Repository lista, _ValorRepository valor, List<String> roles) {
    final c = ProviderContainer(overrides: [
      sesionProvider.overrideWith((ref) => LoyaltySessionNotifier(loyaltySession(roles: roles))),
      inventoryProvider.overrideWith((ref) => InventoryNotifier(inventoryRepository: lista)),
      inventoryValorRepositoryProvider.overrideWithValue(valor),
    ]);
    addTearDown(c.dispose);
    return c;
  }

  test('el provider pide el valor al montarse y en cada carga nueva de la lista', () async {
    final valor = _ValorRepository();
    final c = contenedor(_Repository(), valor,
        const ['VER_MONTOS_INVENTARIO', 'PRODUCTOS_MOSTRAR_PRECIO_COMPRA']);
    await c.read(inventoryProvider.notifier).loadInventory(3, search: 'arroz');
    c.listen(inventoryValorProvider, (_, _) {});
    await Future<void>.delayed(Duration.zero);
    expect(valor.calls.single, {'idPuntoVenta': 3, 'clave': 'arroz'});
    expect(c.read(inventoryValorProvider).valor?.valorTotal, 50);

    final llamadas = valor.calls.length;
    await c.read(inventoryProvider.notifier).setSituacionCosto(SituacionCostoInventario.sinCosto);
    expect(valor.calls.length, llamadas, reason: 'la situación no cambia el valor');

    await c.read(inventoryProvider.notifier).setStockFilter(InventoryStockFilter.agotado);
    expect(valor.calls.last['limiteStock'], 'STOCK_AGOTADO');
  });

  test('sin los dos permisos no consulta el valor', () async {
    final valor = _ValorRepository();
    final c = contenedor(_Repository(), valor, const ['VER_MONTOS_INVENTARIO']);
    await c.read(inventoryProvider.notifier).loadInventory(3);
    c.listen(inventoryValorProvider, (_, _) {});
    await c.read(inventoryProvider.notifier).loadInventory(3);
    expect(valor.calls, isEmpty);
  });
}
