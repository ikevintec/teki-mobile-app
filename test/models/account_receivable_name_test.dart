import 'package:flutter_test/flutter_test.dart';
import 'package:teki_app/src/data/models/teki_model/account_receivable.dart';
import 'package:teki_app/src/data/models/teki_model/customer.dart';

void main() {
  test('nombre del comprobante prevalece sin modificar ficha ni JSON', () {
    final customer = Customer(
      id: 10,
      razonSocial: 'Clientes varios',
      porDefecto: true,
    );
    final account = AccountsReceivable(
      cliente: customer,
      denominacionReceptor: ' Ana crédito ',
    );
    final before = account.toJson();
    expect(account.nombreReceptor, 'Ana crédito');
    expect(account.cliente, same(customer));
    expect(customer.razonSocial, 'Clientes varios');
    expect(account.toJson(), before);
  });
  for (final name in <String?>[null, '', '   ']) {
    test('contrato antiguo sin receptor ($name) usa nombre de ficha', () {
      final account = AccountsReceivable(
        cliente: Customer(razonSocial: 'Cliente identificado'),
        denominacionReceptor: name,
      );
      expect(account.nombreReceptor, 'Cliente identificado');
    });
  }
  test('cuenta sin receptor y sin ficha usa marcador', () {
    expect(AccountsReceivable().nombreReceptor, '--');
    expect(
      AccountsReceivable(cliente: Customer(razonSocial: ' ')).nombreReceptor,
      '--',
    );
  });
  test(
    'respuesta API plana conserva nombre específico aunque cliente sea genérico',
    () {
      final account = AccountsReceivable.fromJson({
        'tipoCuenta': 'CC',
        'denominacionReceptor': 'Ana crédito',
        'cliente': {
          'id': 10,
          'razonSocial': 'Clientes varios',
          'porDefecto': true,
        },
      });
      expect(account.nombreReceptor, 'Ana crédito');
      expect(account.toJson()['cliente']['razonSocial'], 'Clientes varios');
    },
  );
}
