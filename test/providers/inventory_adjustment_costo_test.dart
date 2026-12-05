import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teki_app/src/data/models/response/inventory_adjustment_response.dart';
import 'package:teki_app/src/data/models/teki_model/inventory_adjustment.dart';
import 'package:teki_app/src/data/models/teki_model/inventory_adjustment_detail.dart';
import 'package:teki_app/src/data/models/teki_model/product.dart';
import 'package:teki_app/src/domain/repositories/inventory_adjustment_repository.dart';
import 'package:teki_app/src/presentation/screens/inventory_adjustment/widgets/costo_ajuste_field.dart';
import 'package:teki_app/src/providers/inventory_adjustment/inventory_adjustment_provider.dart';
import 'package:teki_app/src/utils/costo_ajuste.dart';

class _Repo implements InventoryAdjustmentRepository {
  final double? costo;
  _Repo(this.costo);

  @override
  Future<InventoryAdjustmentResponse> getAdjustments(Map<String, dynamic> params) => throw UnimplementedError();

  @override
  Future<InventoryAdjustment> saveAdjustment(InventoryAdjustment adjustment) => throw UnimplementedError();

  @override
  Future<double?> costoActual(int idProducto, int idPuntoVenta) async => costo;
}

void main() {
  dotenv.loadFromString(envString: 'API_URL=https://example.invalid/api');

  group('reglas del costo en ajustes', () {
    test('el costo con IGV se guarda sin IGV', () {
      expect(costoSinIgv(70.8, true, 0.18), closeTo(60, 1e-6));
      expect(costoSinIgv(60, false, 0.18), 60);
    });

    test('solo un producto gravado con tasa vigente admite escribir con IGV', () {
      expect(costoAdmiteIgv('10', 0.18), isTrue);
      expect(costoAdmiteIgv(null, 0.18), isTrue);
      expect(costoAdmiteIgv('20', 0.18), isFalse);
      expect(costoAdmiteIgv('10', 0), isFalse);
    });

    test('el costo vigente se sugiere con 2 decimales en el modo elegido', () {
      expect(costoSugerido(50.9259, true, 0.18), '60.09');
      expect(costoSugerido(50.9259, false, 0.18), '50.93');
    });

    test('el detalle envía el costo solo cuando el usuario lo indicó', () {
      expect(InventoryAdjustmentDetail(tipo: 'ENTRADA', cantidad: 2, costoUnitario: 60).toJson()['costoUnitario'], 60);
      expect(InventoryAdjustmentDetail(tipo: 'ENTRADA', cantidad: 2).toJson().containsKey('costoUnitario'), isFalse);
      expect(InventoryAdjustmentDetail.fromJson({'valorCosto': 407.41}).valorCosto, 407.41);
    });
  });

  group('estado del ajuste', () {
    test('carga el costo vigente y guarda el que escribe el usuario', () async {
      final notifier = InventoryAdjustmentNotifier(adjustmentRepository: _Repo(50));
      final producto = Product(id: 7, nombre: 'Jabón');
      notifier.addItem(producto, stockActual: 10);
      expect(notifier.state.items.first.costoCargado, isFalse);

      await notifier.cargarCostoActual(producto, 1);
      expect(notifier.state.items.first.costoActual, 50);
      expect(notifier.state.items.first.costoCargado, isTrue);

      notifier.updateNuevoStock(0, 12);
      expect(notifier.state.items.first.costoAplicado, 50);
      notifier.updateCostoUnitario(0, 60);
      expect(notifier.state.items.first.costoAplicado, 60);
      // Cambiar el stock no pierde el costo escrito.
      notifier.updateNuevoStock(0, 13);
      expect(notifier.state.items.first.costoUnitario, 60);
      // En una salida manda el costo vigente, no el escrito.
      notifier.updateNuevoStock(0, 8);
      expect(notifier.state.items.first.costoAplicado, 50);
      notifier.updateCostoUnitario(0, 0);
      expect(notifier.state.items.first.costoUnitario, isNull);
    });
  });

  group('campo de costo', () {
    Future<InventoryAdjustmentNotifier> montar(WidgetTester tester, {double? costo, required double nuevoStock}) async {
      final notifier = InventoryAdjustmentNotifier(adjustmentRepository: _Repo(costo));
      final producto = Product(id: 7, nombre: 'Jabón', tipoAfectacion: '20');
      notifier.addItem(producto, stockActual: 10);
      await notifier.cargarCostoActual(producto, 1);
      notifier.updateNuevoStock(0, nuevoStock);
      await tester.pumpWidget(ProviderScope(
        overrides: [inventoryAdjustmentProvider.overrideWith((ref) => notifier)],
        child: MaterialApp(
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) =>
                  CostoAjusteField(index: 0, item: ref.watch(inventoryAdjustmentProvider).items.first),
            ),
          ),
        ),
      ));
      return notifier;
    }

    testWidgets('entrada: precarga el costo vigente y no envía nada si no se toca', (tester) async {
      final notifier = await montar(tester, costo: 50, nuevoStock: 12);
      expect(tester.widget<TextField>(find.byKey(const Key('costo-ajuste'))).controller!.text, '50.00');
      expect(find.textContaining('Es lo que te cuesta hoy'), findsOneWidget);
      expect(notifier.state.items.first.costoUnitario, isNull);

      await tester.enterText(find.byKey(const Key('costo-ajuste')), '60');
      await tester.pump();
      expect(notifier.state.items.first.costoUnitario, 60);
      expect(find.textContaining('Tu inventario sube S/ 120.00'), findsOneWidget);
    });

    testWidgets('entrada sin costo: avisa y deja el campo vacío', (tester) async {
      await montar(tester, costo: null, nuevoStock: 12);
      expect(tester.widget<TextField>(find.byKey(const Key('costo-ajuste'))).controller!.text, '');
      expect(find.textContaining('aún no tiene costo'), findsOneWidget);
    });

    testWidgets('salida: no pide costo, solo informa cuánto baja el inventario', (tester) async {
      await montar(tester, costo: 50, nuevoStock: 8);
      expect(find.byKey(const Key('costo-ajuste')), findsNothing);
      expect(find.textContaining('Salen 2 que te costaron S/ 50.00'), findsOneWidget);
      expect(find.textContaining('Tu inventario baja S/ 100.00'), findsOneWidget);
    });
  });
}
