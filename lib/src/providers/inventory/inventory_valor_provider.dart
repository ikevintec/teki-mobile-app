import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:teki_app/src/data/models/teki_model/valor_inventario.dart';
import 'package:teki_app/src/data/repositories/inventory_valor_repository_impl.dart';
import 'package:teki_app/src/domain/repositories/inventory_valor_repository.dart';
import 'package:teki_app/src/providers/config/config.dart';
import 'package:teki_app/src/providers/inventory/inventory_provider.dart';

/// Ver el valor exige los dos permisos, igual que la web.
bool puedeVerValorInventario(SesionState sesion) =>
    sesion.hasPermission('VER_MONTOS_INVENTARIO') &&
    sesion.hasPermission('PRODUCTOS_MOSTRAR_PRECIO_COMPRA');

final inventoryValorRepositoryProvider =
    Provider<InventoryValorRepository>((ref) => InventoryValorRepositoryImpl());

/// Sigue a la lista: lo usan la pestaña del dashboard y la pantalla de
/// inventario, sin cableado en cada una.
final inventoryValorProvider =
    StateNotifierProvider.autoDispose<InventoryValorNotifier, InventoryValorState>((ref) {
  final notifier = InventoryValorNotifier(repository: ref.read(inventoryValorRepositoryProvider));
  void cargar(InventoryState lista, {bool forzar = true}) {
    final idPuntoVenta = lista.idPuntoVenta;
    if (idPuntoVenta == null || !puedeVerValorInventario(ref.read(sesionProvider))) return;
    notifier.load(idPuntoVenta,
        clave: lista.filterGlobal, stockFilter: lista.stockFilter, forzar: forzar);
  }

  // La tarjeta se monta con la lista ya cargada: pide el valor de esos filtros.
  cargar(ref.read(inventoryProvider));
  // Cada carga nueva de la lista (no la paginación) lo refresca.
  ref.listen<InventoryState>(inventoryProvider, (previous, next) {
    if (!next.isLoading || next.pageNumber != 0 || next.items.isNotEmpty) return;
    // Cambiar solo la situación no altera el valor: evita pedirlo de nuevo.
    cargar(next, forzar: previous?.situacionCosto == next.situacionCosto);
  });
  return notifier;
});

class InventoryValorState {
  /// null: sin datos (cargando, sin endpoint en el backend o con error).
  final ValorInventario? valor;

  const InventoryValorState({this.valor});
}

/// Valor al costo de la lista filtrada. Como la web, ignora la situación de
/// costo y `conStock`: solo punto de venta, búsqueda y límite de stock.
class InventoryValorNotifier extends StateNotifier<InventoryValorState> {
  final InventoryValorRepository repository;
  int _version = 0;
  String? _ultimaClave;

  InventoryValorNotifier({required this.repository})
      : super(const InventoryValorState());

  static Map<String, dynamic> params(
    int idPuntoVenta, {
    String? clave,
    InventoryStockFilter stockFilter = InventoryStockFilter.todos,
  }) =>
      {
        'idPuntoVenta': idPuntoVenta,
        if (clave != null && clave.isNotEmpty) 'clave': clave,
        if (stockFilter == InventoryStockFilter.bajo) 'limiteStock': 'STOCK_MINIMO',
        if (stockFilter == InventoryStockFilter.agotado) 'limiteStock': 'STOCK_AGOTADO',
      };

  Map<String, dynamic>? _params;

  /// Pide el valor si cambiaron los filtros (o siempre con [forzar]).
  Future<void> load(
    int idPuntoVenta, {
    String? clave,
    InventoryStockFilter stockFilter = InventoryStockFilter.todos,
    bool forzar = false,
  }) async {
    final p = params(idPuntoVenta, clave: clave, stockFilter: stockFilter);
    final llave = p.toString();
    if (!forzar && llave == _ultimaClave) return;
    _ultimaClave = llave;
    _params = p;
    final version = ++_version;
    final valor = await repository.getValor(p);
    if (!mounted || version != _version) return;
    state = InventoryValorState(valor: valor);
  }

  /// Productos con costo fuera de escala, con los mismos filtros del valor.
  Future<List<CostoPorRevisar>> costosPorRevisar() async {
    final p = _params;
    if (p == null) return const [];
    return repository.getCostosPorRevisar(p);
  }
}
