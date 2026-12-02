import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teki_app/src/data/models/response/login.dart';
import 'package:teki_app/src/data/models/teki_model/config.dart';
import 'package:teki_app/src/data/models/teki_model/product.dart';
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
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Images implements ImageRepository {
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Session extends SesionNotifier {
  _Session() : super(saleStationRepository: _Stations()) {
    state = SesionState(login: LoginResponse(user: User(id: 1)), config: ConfigCompany(igv: 0.18));
  }
}

final _unidades = [UnitCode(id: 1, codigo: 'NIU')];

void main() {
  late ProviderContainer container;
  late ProductFormNotifier form;

  setUp(() {
    container = ProviderContainer(overrides: [
      sesionProvider.overrideWith((ref) => _Session()),
      productFormProvider.overrideWith(
          (ref) => ProductFormNotifier(ref: ref, productsRepository: _Products(), imageRepository: _Images())),
    ]);
    form = container.read(productFormProvider.notifier);
  });

  tearDown(() => container.dispose());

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
}
