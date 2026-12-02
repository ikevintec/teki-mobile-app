import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:toastification/toastification.dart';
import 'package:teki_app/src/presentation/screens/pedidos/pedido_form.dart';
import 'package:teki_app/src/presentation/screens/pedidos/pedidos_screen.dart';
import 'package:teki_app/src/providers/config/config.dart';
import 'package:teki_app/src/providers/sale/products/products_sales_provider.dart';
import 'package:teki_app/src/utils/api_client.constant.dart';
import '../support/loyalty_fixture.dart';
import '../support/pedidos_fixture.dart';
import '../support/pedidos_opciones_fixture.dart';

const nombre = 'Arroz extra 1 kg';

Future<ProviderContainer> abrirConLinea(WidgetTester t) async {
  Get.reset();
  SharedPreferences.setMockInitialValues({});
  ApiClient.dio = Dio(BaseOptions(baseUrl: 'https://example.invalid/api'))
    ..httpClientAdapter = (PedidosOpcionesAdapter()..comercial = false);
  final c = ProviderContainer(
    overrides: [
      sesionProvider.overrideWith(
        (_) => LoyaltySessionNotifier(pedidosSession()),
      ),
    ],
  );
  addTearDown(c.dispose);
  await t.pumpWidget(
    UncontrolledProviderScope(
      container: c,
      child: ToastificationWrapper(
        child: GetMaterialApp(
          theme: ThemeData(fontFamily: 'Roboto'),
          home: const PedidosScreen(),
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
  await t.tap(find.text('Nuevo pedido'));
  await t.pumpAndSettle();
  await t.tap(find.text('Agregar productos'));
  await t.pumpAndSettle();
  await t.enterText(find.widgetWithText(TextField, 'Buscar producto'), 'Arroz');
  await t.pumpAndSettle();
  await t.tap(find.byTooltip('Agregar $nombre'));
  await t.pumpAndSettle();
  await t.tap(find.text('Listo'));
  await t.pumpAndSettle();
  final f = ProviderScope.containerOf(t.element(find.byType(PedidoForm)));
  expect(f.read(productSaleProvider).productsSales, hasLength(1));
  return f;
}

void main() {
  setUpAll(() async {
    final font = FontLoader('Roboto')
      ..addFont(rootBundle.load('assets/fonts/Roboto-Regular.ttf'));
    await font.load();
  });

  testWidgets('la X del pedido se puede deshacer', (t) async {
    final f = await abrirConLinea(t);
    await t.tap(find.byTooltip('Quitar producto'));
    await t.pumpAndSettle();
    expect(f.read(productSaleProvider).productsSales, isEmpty);
    expect(find.text('Deshacer'), findsOneWidget);
    await t.tap(find.text('Deshacer'));
    await t.pumpAndSettle();
    final lineas = f.read(productSaleProvider).productsSales;
    expect(lineas, hasLength(1));
    expect(lineas.single.descripcion, nombre);
  });

  testWidgets('pedido vaciado con la X sale sin preguntar', (t) async {
    await abrirConLinea(t);
    await t.tap(find.byTooltip('Quitar producto'));
    await t.pumpAndSettle();
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('¿Salir del pedido?'), findsNothing);
    expect(find.byType(PedidoForm), findsNothing);
    // El "Deshacer" no se queda en la lista de pedidos.
    expect(find.text('Deshacer'), findsNothing);
  });

  testWidgets('pedido con productos sigue preguntando al salir', (t) async {
    await abrirConLinea(t);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('¿Salir del pedido?'), findsOneWidget);
  });
}
