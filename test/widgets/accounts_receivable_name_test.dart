import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
// ignore: implementation_imports
import 'package:google_fonts/src/google_fonts_base.dart' as fonts;
import 'package:teki_app/src/presentation/screens/accounts_receivable/list_accounts_receivable.dart';
import 'package:teki_app/src/providers/accounts_receivable/accounts_receivable_notifier.dart';
import 'package:teki_app/src/providers/config/config.dart';
import 'package:teki_app/src/utils/api_client.constant.dart';
import '../support/accounts_receivable_name_fixture.dart';
import '../support/direct_checkout_fixture.dart' show TestManifest;
import '../support/loyalty_fixture.dart';
import '../support/pedidos_fixture.dart';

void main() => runAccountsReceivableNameTests();

void runAccountsReceivableNameTests({
  bool native = false,
  Future<void> Function(String)? capture,
}) {
  setUp(() async {
    GoogleFonts.config.allowRuntimeFetching = native;
    if (!native) {
      fonts.assetManifest = TestManifest();
      final font = await rootBundle.load('assets/fonts/Roboto-Regular.ttf');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMessageHandler('flutter/assets', (_) async => font);
    }
  });
  tearDown(() {
    if (!native) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMessageHandler('flutter/assets', null);
    }
  });
  for (final type in ['CC', 'CP']) {
    testWidgets(
      '$type: nombre correcto en listado, acciones, amortización y detalle',
      (tester) async {
        dotenv.loadFromString(envString: 'API_URL=https://example.invalid/api');
        final adapter = AccountsReceivableNameAdapter(tipoCuenta: type);
        ApiClient.dio = Dio(BaseOptions(baseUrl: 'https://example.invalid/api'))
          ..httpClientAdapter = adapter;
        final container = ProviderContainer(
          overrides: [
            sesionProvider.overrideWith(
              (_) => LoyaltySessionNotifier(pedidosSession()),
            ),
          ],
        );
        await tester.runAsync(
          () => container
              .read(accountsReceivableProvider(type).notifier)
              .loadFirstPage(),
        );
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              home: Scaffold(
                appBar: AppBar(
                  title: Text(
                    type == 'CC' ? 'Cuentas por cobrar' : 'Cuentas por pagar',
                  ),
                ),
                body: AccountsReceivableListSection(tipoCuenta: type),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final name = type == 'CC'
            ? 'Ana crédito de prueba'
            : 'Proveedor de prueba';
        expect(find.text(name), findsOneWidget);
        expect(find.text('Clientes varios'), findsNothing);
        await capture?.call('$type-listado');
        await tester.tap(find.text(name));
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byType(BottomSheet),
            matching: find.text(name),
          ),
          findsOneWidget,
        );
        await capture?.call('$type-acciones');
        await tester.tap(find.text('Amortizar'));
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byType(DraggableScrollableSheet),
            matching: find.text(name),
          ),
          findsOneWidget,
        );
        await capture?.call('$type-amortizacion');
        await tester.tap(find.text('Ver más'));
        await tester.pumpAndSettle();
        expect(find.text(name), findsWidgets);
        expect(
          find.text(type == 'CC' ? 'Cliente' : 'Proveedor'),
          findsOneWidget,
        );
        expect(find.text('Clientes varios'), findsNothing);
        await capture?.call('$type-detalle');
        expect(
          container
              .read(accountsReceivableProvider(type))
              .accounts
              .single
              .cliente!
              .razonSocial,
          'Clientes varios',
        );
        expect(adapter.requests.every((r) => r.method == 'GET'), isTrue);
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
        container.dispose();
        ApiClient.dio.close(force: true);
      },
    );
  }
}
