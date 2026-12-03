import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reactive_forms/reactive_forms.dart';
import 'package:teki_app/src/data/models/teki_model/product.dart';
import 'package:teki_app/src/data/models/teki_model/product_price.dart';
import 'package:teki_app/src/presentation/screens/sale/products/widgets/product_item_card.dart';
import '../support/envase_sale_fixture.dart';

void main() {
  for (final width in [390.0, 768.0]) {
    testWidgets('cantidad por botones y modal conserva precio manual a $width', (tester) async {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final item = Product(id: 10, moneda: 'PEN', igv: false, tipoAfectacion: '20',
        preciosVenta: [ProductPrice(tipoPrecio: 'POR_DEFECTO', precio: 15),
          ProductPrice(tipoPrecio: 'MAYOREO', precio: 8, unidadesMayoreo: 5)]);
      final h = SaleHarness(initial(testLine()).copyWith(productsSales: []));
      addTearDown(h.dispose);
      h.setProductsSales(item, null);
      h.setPrecioProductSale(0, 13);
      final form = FormGroup({'quantity': FormControl<double>(value: 1)});
      addTearDown(form.dispose);
      await tester.pumpWidget(ProviderScope(child: MaterialApp(home: Scaffold(
        body: StatefulBuilder(builder: (context, setState) => Column(children: [
          QuantityControl(formGroup: form, onQuantityChanged: () {
            h.setCantidadProductSale(0, form.control('quantity').value as double);
            setState(() {});
          }),
          Text('Total: ${h.ref.sink.ticket.totalVenta!.toStringAsFixed(2)}'),
        ])),
      ))));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.add));
      await tester.pumpAndSettle();
      expect(find.text('Total: 26.00'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.remove));
      await tester.pumpAndSettle();
      expect(find.text('Total: 13.00'), findsOneWidget);
      await tester.tap(find.text('1'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), '6.5');
      await tester.tap(find.text('Aceptar'));
      await tester.pumpAndSettle();
      expect(find.text('Total: 84.50'), findsOneWidget);
      expect(h.snapshot.productsSales.single.precioManual, isTrue);
      expect(h.ref.sink.ticket.totalIgv ?? 0, 0);
      expect(tester.takeException(), isNull);
    });
  }
}
