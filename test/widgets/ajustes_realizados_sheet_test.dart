import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teki_app/src/data/models/response/inventory_adjustment_response.dart';
import 'package:teki_app/src/data/models/teki_model/inventory_adjustment.dart';
import 'package:teki_app/src/data/models/teki_model/inventory_adjustment_detail.dart';
import 'package:teki_app/src/data/models/teki_model/product.dart';
import 'package:teki_app/src/domain/repositories/inventory_adjustment_repository.dart';
import 'package:teki_app/src/presentation/screens/inventory/widgets/ajustes_realizados_sheet.dart';

class _Repo implements InventoryAdjustmentRepository {
  Map<String, dynamic>? params;

  @override
  Future<InventoryAdjustmentResponse> getAdjustments(Map<String, dynamic> params) async {
    this.params = params;
    return InventoryAdjustmentResponse(
      content: [
        InventoryAdjustment(id: 2, motivo: 'Merma', items: [
          InventoryAdjustmentDetail(producto: Product(nombre: 'Jabón'), tipo: 'SALIDA', cantidad: 3, valorCosto: 61.31),
        ]),
        InventoryAdjustment(id: 1, motivo: 'Conteo', items: [
          InventoryAdjustmentDetail(producto: Product(nombre: 'Arroz'), tipo: 'ENTRADA', cantidad: 2, valorCosto: 60),
          InventoryAdjustmentDetail(producto: Product(nombre: 'Sal'), tipo: 'ENTRADA', cantidad: 1),
        ]),
      ],
      empty: false, first: true, last: true, number: 0, size: 20, totalElements: 2, totalPages: 1,
      sort: null, pageable: null,
    );
  }

  @override
  Future<InventoryAdjustment> saveAdjustment(InventoryAdjustment adjustment) => throw UnimplementedError();

  @override
  Future<double?> costoActual(int idProducto, int idPuntoVenta) async => null;
}

void main() {
  Future<_Repo> montar(WidgetTester tester, {required bool verCosto}) async {
    final repo = _Repo();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: AjustesRealizadosSheet(idPuntoVenta: 9, verCosto: verCosto, repository: repo)),
    ));
    await tester.pumpAndSettle();
    return repo;
  }

  testWidgets('lista los ajustes de la sede con lo que entró, salió y su valor al costo', (tester) async {
    final repo = await montar(tester, verCosto: true);
    expect(repo.params!['idPuntoVenta'], 9);
    expect(find.text('Merma'), findsOneWidget);
    expect(find.text('−3'), findsOneWidget);
    expect(find.text('S/ 61.31'), findsOneWidget);
    expect(find.text('+2'), findsOneWidget);
    expect(find.text('S/ 60.00'), findsOneWidget);
    expect(find.text('sin valor'), findsOneWidget);
  });

  testWidgets('sin permiso de costos no muestra importes', (tester) async {
    await montar(tester, verCosto: false);
    expect(find.text('Merma'), findsOneWidget);
    expect(find.textContaining('S/'), findsNothing);
    expect(find.text('sin valor'), findsNothing);
  });
}
