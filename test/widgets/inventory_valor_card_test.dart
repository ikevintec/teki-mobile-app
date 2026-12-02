import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
// Google Fonts expone assetManifest para pruebas sin solicitudes de fuentes.
// ignore: implementation_imports
import 'package:google_fonts/src/google_fonts_base.dart' as fonts;
import 'package:teki_app/src/data/models/response/inventory_response.dart';
import 'package:teki_app/src/data/models/teki_model/inventory.dart';
import 'package:teki_app/src/data/models/teki_model/valor_inventario.dart';
import 'package:teki_app/src/domain/repositories/inventory_repository.dart';
import 'package:teki_app/src/domain/repositories/inventory_valor_repository.dart';
import 'package:teki_app/src/presentation/screens/inventory/inventory_sections/inventory_list_section.dart';
import 'package:teki_app/src/providers/config/config.dart';
import 'package:teki_app/src/providers/inventory/inventory_provider.dart';
import 'package:teki_app/src/providers/inventory/inventory_valor_provider.dart';
import '../support/loyalty_fixture.dart';

const _permisos = ['VER_MONTOS_INVENTARIO', 'PRODUCTOS_MOSTRAR_PRECIO_COMPRA'];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    fonts.assetManifest = _TestFontManifest();
    final data = await rootBundle.load(
      'packages/cupertino_icons/assets/CupertinoIcons.ttf',
    );
    // Fuentes con un TTF local; las imágenes de la tarjeta, desde el proyecto.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMessageHandler('flutter/assets', (message) async {
          final key = utf8.decode(message!.buffer.asUint8List());
          if (key == 'AssetManifest.bin') {
            return const StandardMessageCodec().encodeMessage(
              <String, Object>{},
            );
          }
          if (key.startsWith('assets/')) {
            return ByteData.sublistView(File(key).readAsBytesSync());
          }
          return data;
        });
    // Precarga las variantes usadas: si una fuente termina de cargar entre el
    // layout y el paint de un frame, TextPainter falla con 'debugSize == size'.
    for (final w in [
      FontWeight.w400,
      FontWeight.w500,
      FontWeight.w600,
      FontWeight.w700,
      FontWeight.w800,
    ]) {
      GoogleFonts.roboto(fontWeight: w);
      GoogleFonts.raleway(fontWeight: w);
    }
    await GoogleFonts.pendingFonts();
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMessageHandler('flutter/assets', null);
    fonts.assetManifest = null;
  });

  Future<_Repository> mount(
    WidgetTester tester, {
    List<String> roles = _permisos,
    ValorInventario? valor,
    List<Inventory>? items,
  }) async {
    final repo = _Repository(items ?? [Inventory(id: 1, stock: -3)]);
    final inventario = InventoryNotifier(inventoryRepository: repo);
    await inventario.loadInventory(1);
    final valorNotifier = InventoryValorNotifier(
      repository: _ValorRepository(valor),
    );
    await valorNotifier.load(1);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sesionProvider.overrideWith(
            (ref) => LoyaltySessionNotifier(loyaltySession(roles: roles)),
          ),
          inventoryProvider.overrideWith((ref) => inventario),
          inventoryValorProvider.overrideWith((ref) => valorNotifier),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) => InventoryListSection(
                items: ref.watch(inventoryProvider).items,
                idPuntoVenta: 1,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return repo;
  }

  const valor = ValorInventario(
    valorTotal: 1234.5,
    unidadesPendientes: 2,
    productosPendientes: 1,
    unidadesFaltantes: 3,
    productosFaltantes: 1,
    productosPorRevisar: 2,
  );

  testWidgets('muestra el valor, los avisos y filtra los faltantes', (
    tester,
  ) async {
    final repo = await mount(tester, valor: valor);
    expect(find.text('S/ 1,234.50'), findsOneWidget);
    expect(find.textContaining('2 unidades sin costo'), findsOneWidget);
    expect(
      find.textContaining('Faltantes: 3 unidades en 1 producto'),
      findsOneWidget,
    );
    expect(find.text('2 costos por revisar'), findsOneWidget);

    await tester.tap(find.text('Ver productos').last);
    await tester.pumpAndSettle();
    expect(repo.calls.last['situacionCosto'], 'STOCK_NEGATIVO');
    expect(
      find.text('Mostrando solo productos con stock negativo.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Quitar filtro'));
    await tester.pumpAndSettle();
    expect(repo.calls.last.containsKey('situacionCosto'), isFalse);
    expect(find.text('Quitar filtro'), findsNothing);

    await tester.tap(find.text('2 costos por revisar'));
    await tester.pumpAndSettle();
    expect(find.text('Costos por revisar'), findsOneWidget);
    expect(find.textContaining('99 999'), findsOneWidget);
  });

  testWidgets('sin los dos permisos o sin datos no hay tarjeta', (
    tester,
  ) async {
    await mount(tester, valor: valor, roles: const ['VER_MONTOS_INVENTARIO']);
    expect(find.textContaining('Valor del inventario'), findsNothing);
    await mount(tester);
    expect(find.textContaining('Valor del inventario'), findsNothing);
  });

  testWidgets(
    'stock negativo se lee como faltante y el detalle muestra el costo',
    (tester) async {
      await mount(
        tester,
        items: [
          Inventory(id: 1, stock: -3, estadoCostoStock: 'PENDIENTE'),
          Inventory(id: 2, stock: 0),
        ],
      );
      expect(find.text('FALTAN'), findsOneWidget);
      expect(find.text('AGOTADO'), findsOneWidget);

      await tester.tap(find.text('FALTAN'));
      await tester.pumpAndSettle();
      expect(find.text('faltan 3 '), findsOneWidget);
      expect(find.text('Costo unitario: —'), findsOneWidget);
      expect(find.text('Sin costo'), findsOneWidget);
    },
  );
}

class _Repository implements InventoryRepository {
  final List<Inventory> items;
  final calls = <Map<String, dynamic>>[];
  _Repository(this.items);

  @override
  Future<InventoryResponse> getInventory(Map<String, dynamic> params) async {
    calls.add(Map.of(params));
    return InventoryResponse(
      content: items,
      empty: false,
      first: true,
      last: true,
      number: 0,
      size: items.length,
      totalElements: items.length,
      totalPages: 1,
      sort: null,
      pageable: null,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ValorRepository implements InventoryValorRepository {
  final ValorInventario? valor;
  _ValorRepository(this.valor);

  @override
  Future<ValorInventario?> getValor(Map<String, dynamic> params) async => valor;

  @override
  Future<List<CostoPorRevisar>> getCostosPorRevisar(
    Map<String, dynamic> params,
  ) async => const [
    CostoPorRevisar(nombre: 'Gaseosa', stock: 99999, motivo: 'STOCK_CENTINELA'),
  ];
}

class _TestFontManifest extends Fake implements AssetManifest {
  @override
  List<String> listAssets() => [
    for (final family in ['Roboto', 'Raleway'])
      for (final weight in [
        'Regular',
        'Medium',
        'SemiBold',
        'Bold',
        'ExtraBold',
      ])
        '$family-$weight.ttf',
  ];
}
