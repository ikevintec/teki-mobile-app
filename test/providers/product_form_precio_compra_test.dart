import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:teki_app/src/presentation/screens/product/sections/precios_section.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teki_app/src/data/models/response/login.dart';
import 'package:teki_app/src/data/models/teki_model/config.dart';
import 'package:teki_app/src/data/models/teki_model/product.dart';
import 'package:teki_app/src/data/models/teki_model/product_price.dart';
import 'package:teki_app/src/data/models/teki_model/unit_code.dart';
import 'package:teki_app/src/data/models/teki_model/user.dart';
import 'package:teki_app/src/domain/repositories/image_repository.dart';
import 'package:teki_app/src/domain/repositories/products_repository.dart';
import 'package:teki_app/src/domain/repositories/sale_station_repository.dart';
import 'package:teki_app/src/providers/config/config.dart';
import 'package:teki_app/src/providers/formularios/product_form.dart';

class _Stations implements SaleStationRepository {
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Products implements ProductsRepository {
  final eliminados = <int>[];

  @override
  Future<void> deleteProductPrice(int id) async => eliminados.add(id);

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Images implements ImageRepository {
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Session extends SesionNotifier {
  _Session({double? igv = 0.18}) : super(saleStationRepository: _Stations()) {
    state = SesionState(login: LoginResponse(user: User(id: 1)), config: ConfigCompany(igv: igv, preciosIncluidoIgv: true));
  }
}

final _unidades = [UnitCode(id: 1, codigo: 'NIU')];

void main() {
  late ProviderContainer container;
  late ProductFormNotifier form;
  late _Products productos;

  setUp(() {
    productos = _Products();
    container = ProviderContainer(overrides: [
      sesionProvider.overrideWith((ref) => _Session()),
      productFormProvider.overrideWith(
          (ref) => ProductFormNotifier(ref: ref, productsRepository: productos, imageRepository: _Images())),
    ]);
    form = container.read(productFormProvider.notifier);
  });

  tearDown(() => container.dispose());

  for (final width in [390.0, 768.0]) {
    testWidgets('ficha exonerada muestra registrado15 y cobro17.70 sin cambiar datos a $width', (tester) async {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      form.loadDataFromProduct(Product(id: 1, nombre: 'Exonerado QA', tipoAfectacion: '20', igv: false,
        precioCompra: 0, preciosVenta: [ProductPrice(tipoPrecio: 'POR_DEFECTO', nombre: 'General', precio: 15)]), [], _unidades);
      await tester.pumpWidget(UncontrolledProviderScope(container: container,
        child: MaterialApp(home: Scaffold(body: ProductPreciosSection(formKey: GlobalKey<FormState>())))));
      await tester.pumpAndSettle();
      expect(find.textContaining('Importe propuesto:'), findsOneWidget);
      expect(find.textContaining('17.70'), findsOneWidget);
      expect(form.state.preciosVenta.single.precio, 15);
      expect(form.state.product.igv, false);
      expect(form.state.tipoAfectacion, '20');
      expect(tester.takeException(), isNull);
    });
  }

  test('NULL heredado conserva la representación monetaria al mostrar y guardar el neto', () {
    form.loadDataFromProduct(Product(id: 7, nombre: 'Anterior', tipoAfectacion: '10',
      preciosVenta: [ProductPrice(tipoPrecio: 'POR_DEFECTO', precio: 15)]), [], _unidades);
    expect(form.precioVentaPropuesto(15), closeTo(17.7, 1e-8));
    expect(form.formTomodel().preciosVenta!.single.precioNeto, 15);
    expect(form.state.product.igv, isNull);
  });

  test('el flag NULL de venta no cambia el formato previo del costo al recalcular factor', () {
    form.loadDataFromProduct(Product(id: 7, nombre: 'Anterior', tipoAfectacion: '10',
      precioCompraIncImp: true, precioCompra: 118, precioCompraNeto: 100), [], _unidades);
    form.setFactor(2);
    expect(form.state.precioCompra, 118);
    expect(form.state.precioCompraNeto, closeTo(100, 1e-8));
    expect(form.state.product.igv, isNull);
  });

  test('gravado con precio sin impuestos: el campo editable es el neto y recalcular no duplica el IGV', () {
    form.loadDataFromProduct(
        Product(nombre: 'G', tipoAfectacion: '10', igv: true, precioCompraIncImp: false, precioCompra: 118, precioCompraNeto: 100),
        [],
        _unidades);
    expect(form.state.precioCompraTemporal, 100);

    form.setFactor(1); // cualquier cambio que dispare changePrice
    expect(form.state.precioCompraNeto, closeTo(100, 1e-9));
    expect(form.state.precioCompra, closeTo(118, 1e-9));
  });

  test('gravado con precio con impuestos: el campo editable sigue siendo el precio de compra', () {
    form.loadDataFromProduct(
        Product(nombre: 'G', tipoAfectacion: '10', igv: true, precioCompraIncImp: true, precioCompra: 118, precioCompraNeto: 100),
        [],
        _unidades);
    expect(form.state.precioCompraTemporal, 118);
    form.setFactor(1);
    expect(form.state.precioCompra, closeTo(118, 1e-9));
    expect(form.state.precioCompraNeto, closeTo(100, 1e-9));
  });

  test('exonerado antiguo con neto dividido entre 1.18: al cargar el neto vuelve al precio de compra', () {
    form.loadDataFromProduct(
        Product(nombre: 'E', tipoAfectacion: '20', igv: true, precioCompraIncImp: true, precioCompra: 11.8, precioCompraNeto: 10),
        [],
        _unidades);
    expect(form.state.precioCompraNeto, 11.8);
    expect(form.state.precioCompra, 11.8);
  });

  test('un paquete exonerado conserva su neto, como en la web', () {
    form.loadDataFromProduct(
        Product(
            nombre: 'K',
            tipoProducto: 'PAQUETE',
            tipoAfectacion: '20',
            precioCompraIncImp: true,
            precioCompra: 11.8,
            precioCompraNeto: 10),
        [],
        _unidades);
    expect(form.state.precioCompraNeto, 10);
  });

  test('el precio de venta guarda su neto como la web: sin IGV solo en gravado con flag igv', () {
    form.loadDataFromProduct(
        Product(nombre: 'G', tipoAfectacion: '10', igv: true, precioCompra: 0, preciosVenta: [
          ProductPrice(tipoPrecio: 'POR_DEFECTO', precio: 11.8, precioNeto: 0),
        ]),
        [],
        _unidades);
    expect(form.formTomodel().preciosVenta!.single.precioNeto, closeTo(10, 1e-9));

    form.loadDataFromProduct(
        Product(nombre: 'E', tipoAfectacion: '20', igv: true, precioCompra: 0, preciosVenta: [
          ProductPrice(tipoPrecio: 'POR_DEFECTO', precio: 11.8, precioNeto: 0),
        ]),
        [],
        _unidades);
    expect(form.formTomodel().preciosVenta!.single.precioNeto, 11.8);

    form.loadDataFromProduct(
        Product(nombre: 'S', tipoAfectacion: '10', igv: false, precioCompra: 0, preciosVenta: [
          ProductPrice(tipoPrecio: 'POR_DEFECTO', precio: 11.8, precioNeto: 0),
        ]),
        [],
        _unidades);
    expect(form.formTomodel().preciosVenta!.single.precioNeto, 11.8);
  });

  test('editar un precio de un producto cargado recalcula la utilidad sobre su precio de compra', () {
    form.loadDataFromProduct(
        Product(
          nombre: 'U',
          tipoAfectacion: '10',
          igv: true,
          precioCompraIncImp: true,
          precioCompra: 20,
          precioCompraNeto: 16.95,
          factor: 2,
          preciosVenta: [ProductPrice(tipoPrecio: 'POR_DEFECTO', precio: 12, precioNeto: 0)],
        ),
        [],
        _unidades);
    expect(form.state.precioCompraPorPieza, closeTo(10, 1e-9));

    form.modifyPrecioVenta(0, (p) => p.copyWith(precio: 15), false);
    expect(form.state.preciosVenta.first.margenUtilidad, closeTo(50, 1e-9));
  });

  test('sin neto guardado se deriva del precio de compra con IGV, como la web', () {
    form.loadDataFromProduct(
        Product(nombre: 'G', tipoAfectacion: '10', igv: true, precioCompraIncImp: true, precioCompra: 118),
        [],
        _unidades);
    expect(form.state.precioCompraNeto, closeTo(100, 1e-9));
  });

  test('apagar y prender el IGV de un inafecto lo devuelve a inafecto', () {
    form.loadDataFromProduct(
        Product(nombre: 'I', tipoAfectacion: '30', igv: true, precioCompraIncImp: true, precioCompra: 10),
        [],
        _unidades);
    form.setGravado(true);
    expect(form.state.tipoAfectacion, '10');
    form.setGravado(false);
    expect(form.state.tipoAfectacion, '30');
  });

  test('una empresa sin tasa propia usa el 18 % al recalcular el precio de compra', () {
    final sinTasa = ProviderContainer(overrides: [
      sesionProvider.overrideWith((ref) => _Session(igv: null)),
      productFormProvider.overrideWith(
          (ref) => ProductFormNotifier(ref: ref, productsRepository: productos, imageRepository: _Images())),
    ]);
    addTearDown(sinTasa.dispose);
    final f = sinTasa.read(productFormProvider.notifier);
    f.loadDataFromProduct(
        Product(nombre: 'G', tipoAfectacion: '10', igv: true, precioCompraIncImp: true, precioCompra: 118, precioCompraNeto: 100),
        [],
        _unidades);
    f.setFactor(1);
    expect(f.state.precioCompraNeto, closeTo(100, 1e-9));
  });

  test('formTomodel no cambia el estado: los nombres siguen para reintentar si falla', () {
    form.loadDataFromProduct(
        Product(nombre: 'G', tipoAfectacion: '10', igv: true, precioCompra: 0, preciosVenta: [
          ProductPrice(tipoPrecio: 'POR_DEFECTO', nombre: 'Público', precio: 11.8),
        ]),
        [],
        _unidades);
    final nombre = form.state.preciosVenta.single.nombre;
    expect(nombre, isNotEmpty);
    expect(form.formTomodel().preciosVenta!.single.nombre, '');
    expect(form.state.preciosVenta.single.nombre, nombre);
  });

  test('precio de compra en 0 no envía un neto en 0 sobre el costo guardado', () {
    form.loadDataFromProduct(
        Product(nombre: 'G', tipoAfectacion: '10', igv: true, precioCompra: 11.8, precioCompraNeto: 10),
        [],
        _unidades);
    form.setPrecioCompraTemporal(0);
    form.changePrice();
    final producto = form.formTomodel();
    expect(producto.precioCompra, 11.8);
    expect(producto.precioCompraNeto, 10);
  });

  test('quitar un precio guardado lo da de baja en el backend; uno nuevo solo sale de la lista', () async {
    form.loadDataFromProduct(
        Product(nombre: 'G', tipoAfectacion: '10', igv: true, preciosVenta: [
          ProductPrice(id: 1, tipoPrecio: 'POR_DEFECTO', precio: 10),
          ProductPrice(id: 2, tipoPrecio: 'MAYOREO', precio: 9),
        ]),
        [],
        _unidades);
    form.addNewPrice();
    await form.removePrice(2);
    expect(productos.eliminados, isEmpty);
    await form.removePrice(1);
    expect(productos.eliminados, [2]);
    expect(form.state.preciosVenta.map((p) => p.id), [1]);
  });
}
